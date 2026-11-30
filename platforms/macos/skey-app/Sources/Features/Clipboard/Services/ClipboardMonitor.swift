import AppKit
import CryptoKit
import Foundation

// MARK: - ClipboardMonitor

/// Detects new clipboard content by polling NSPasteboard.general.changeCount on a background timer
public final class ClipboardMonitor: @unchecked Sendable {
    public static let shared = ClipboardMonitor()

    private let pollInterval: TimeInterval
    private var timer: Timer?
    private var lastChangeCount: Int
    private var onCapture: (@Sendable (CapturedClipboardContent) -> Void)?
    private let captureQueue = DispatchQueue(label: "com.nam088.skey.clipboard.capture", qos: .utility)
    private let stateLock = NSLock()
    private var isCapturing = false
    private var backoffUntil: Date = .distantPast

    public init(pollInterval: TimeInterval = 0.5) {
        self.pollInterval = pollInterval
        self.lastChangeCount = NSPasteboard.general.changeCount
    }

    public func startMonitoring(onCapture: @escaping @Sendable (CapturedClipboardContent) -> Void) {
        stopMonitoring()
        self.onCapture = onCapture
        self.lastChangeCount = NSPasteboard.general.changeCount
        let timer = Timer.scheduledTimer(withTimeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.checkPasteboard()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        onCapture = nil
    }

    private func checkPasteboard() {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChangeCount else { return }

        stateLock.lock()
        let now = Date()
        if isCapturing || now < backoffUntil {
            stateLock.unlock()
            return
        }
        isCapturing = true
        stateLock.unlock()

        lastChangeCount = pasteboard.changeCount

        // Pasteboard capture may decode RTF/images and hash megabytes of data.
        // Keep the polling callback short and move expensive work off the main run loop.
        let callback = onCapture
        captureQueue.async { [weak self] in
            let startedAt = CFAbsoluteTimeGetCurrent()
            let captured = Self.capture(from: pasteboard)
            let elapsed = CFAbsoluteTimeGetCurrent() - startedAt

            if let self {
                self.stateLock.lock()
                self.isCapturing = false
                if elapsed > 2.0 {
                    let backoffSeconds = min(elapsed * 2.0, 10.0)
                    self.backoffUntil = Date().addingTimeInterval(backoffSeconds)
                    skeyLog("Clipboard capture took \(String(format: "%.2f", elapsed))s; backing off for \(String(format: "%.1f", backoffSeconds))s", category: .clipboard)
                }
                self.stateLock.unlock()
            }

            guard let captured else { return }
            callback?(captured)
        }
    }

    private static func isTemporaryFileURL(_ url: URL) -> Bool {
        let path = url.path
        return path.hasPrefix("/var/folders/")
            || path.hasPrefix("/private/var/folders/")
            || path.hasPrefix("/tmp/")
            || path.hasPrefix("/private/tmp/")
            || path.contains("/TemporaryItems/")
    }

    public static func capture(from pasteboard: NSPasteboard) -> CapturedClipboardContent? {
        let markers = Set((pasteboard.types ?? []).map(\.rawValue))
        let sourceBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let saveText = AppSettings.shared.clipboard.saveText
        let saveImages = AppSettings.shared.clipboard.saveImages

        // 1. Files (skip temporary file URLs when image data is present so screenshots/browser images capture as .image)
        if let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL],
           let fileURL = fileURLs.first, fileURL.isFileURL {
            let hasImageData = markers.contains(NSPasteboard.PasteboardType.png.rawValue)
                || markers.contains(NSPasteboard.PasteboardType.tiff.rawValue)
            if !(hasImageData && isTemporaryFileURL(fileURL)) {
                let fileSize = (try? FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? Int) ?? 0
                // Only embed inline payload for small files (<= 2MB) to prevent OOM on large file copies
                let payload: Data? = fileSize <= 2 * 1024 * 1024 ? (try? Data(contentsOf: fileURL)) : nil
                return CapturedClipboardContent(
                    contentType: .fileReference,
                    contentHash: sha256Hex(Data(fileURL.path.utf8)),
                    textContent: fileURL.path,
                    payloadData: payload,
                    payloadSizeBytes: fileSize,
                    sourceBundleID: sourceBundleID,
                    pasteboardTypeMarkers: markers
                )
            }
        }

        // 2. Text / Rich Text (Prioritized: rich editors often attach redundant TIFF/PNG preview blobs)
        if saveText, let string = pasteboard.string(forType: .string), !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if let rtf = pasteboard.data(forType: .rtf) {
                return CapturedClipboardContent(
                    contentType: .richText,
                    contentHash: sha256Hex(Data(string.utf8)),
                    textContent: string,
                    payloadData: rtf,
                    payloadSizeBytes: rtf.count,
                    sourceBundleID: sourceBundleID,
                    pasteboardTypeMarkers: markers
                )
            } else {
                let data = Data(string.utf8)
                return CapturedClipboardContent(
                    contentType: .plainText,
                    contentHash: sha256Hex(data),
                    textContent: string,
                    payloadData: nil,
                    payloadSizeBytes: data.count,
                    sourceBundleID: sourceBundleID,
                    pasteboardTypeMarkers: markers
                )
            }
        }

        // 3. RTF without plain text
        if saveText, let rtf = pasteboard.data(forType: .rtf) {
            let plain = (try? NSAttributedString(data: rtf, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil).string) ?? ""
            if !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return CapturedClipboardContent(
                    contentType: .richText,
                    contentHash: sha256Hex(rtf),
                    textContent: plain,
                    payloadData: rtf,
                    payloadSizeBytes: rtf.count,
                    sourceBundleID: sourceBundleID,
                    pasteboardTypeMarkers: markers
                )
            }
        }

        // 4. Standalone Images (Screenshots, copied image files from Preview/Finder)
        if saveImages, let pngData = pasteboard.data(forType: .png) {
            return CapturedClipboardContent(
                contentType: .image,
                contentHash: sha256Hex(pngData),
                textContent: nil,
                payloadData: pngData,
                payloadSizeBytes: pngData.count,
                sourceBundleID: sourceBundleID,
                pasteboardTypeMarkers: markers
            )
        } else if saveImages, let tiffData = pasteboard.data(forType: .tiff) {
            let finalData: Data
            if let imageRep = NSBitmapImageRep(data: tiffData),
               let compressedPng = imageRep.representation(using: .png, properties: [:]) {
                finalData = compressedPng
            } else {
                finalData = tiffData
            }
            return CapturedClipboardContent(
                contentType: .image,
                contentHash: sha256Hex(finalData),
                textContent: nil,
                payloadData: finalData,
                payloadSizeBytes: finalData.count,
                sourceBundleID: sourceBundleID,
                pasteboardTypeMarkers: markers
            )
        }

        // 5. Plain text fallback
        if saveText, let string = pasteboard.string(forType: .string), !string.isEmpty {
            let data = Data(string.utf8)
            return CapturedClipboardContent(
                contentType: .plainText,
                contentHash: sha256Hex(data),
                textContent: string,
                payloadData: nil,
                payloadSizeBytes: data.count,
                sourceBundleID: sourceBundleID,
                pasteboardTypeMarkers: markers
            )
        }

        return nil
    }

    public static func copyToPasteboard(_ item: ClipboardItem, payloadData: Data? = nil, asPlainText: Bool = false) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        defer {
            if let bundleID = Bundle.main.bundleIdentifier {
                pasteboard.setString(bundleID, forType: NSPasteboard.PasteboardType("org.nspasteboard.source"))
            }
        }

        if asPlainText || item.contentType == .plainText {
            if let text = item.textContent ?? (item.previewText.isEmpty ? nil : item.previewText) {
                pasteboard.setString(text, forType: .string)
            }
            return
        }

        switch item.contentType {
        case .plainText:
            if let text = item.textContent {
                pasteboard.setString(text, forType: .string)
            }
        case .richText:
            if let rtfData = payloadData {
                pasteboard.setData(rtfData, forType: .rtf)
            }
            if let text = item.textContent {
                pasteboard.setString(text, forType: .string)
            }
        case .image:
            if let imageData = payloadData {
                pasteboard.setData(imageData, forType: .png)
            }
        case .fileReference:
            if let path = item.textContent {
                let url = URL(fileURLWithPath: path)
                pasteboard.writeObjects([url as NSURL])
            }
        }
    }

    private static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
