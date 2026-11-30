import AppKit
import SwiftUI

// MARK: - Large Text Preview (Optimized NSTextView)

public struct LargeTextPreviewView: NSViewRepresentable {
    public let text: String

    public init(text: String) {
        self.text = text
    }

    public func makeNSView(context: Context) -> NSScrollView {
        let textView = NSTextView(usingTextLayoutManager: true)
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.drawsBackground = false
        textView.font = NSFont.systemFont(ofSize: 12.5)
        textView.textColor = .labelColor
        textView.textContainerInset = NSSize(width: 4, height: 4)
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.heightTracksTextView = false
        textView.string = text

        let scrollView = NSScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        return scrollView
    }

    public func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView, textView.string != text else { return }
        textView.string = text
    }
}

// MARK: - Premium Glassmorphic Clipboard Preview View

struct ClipboardOCRPreviewState {
    enum Mode {
        case image, selection, transcript
    }

    var mode: Mode = .image
    var lines: [ClipboardOCRService.Line]?
    var selection: [Int: Range<Int>] = [:]
}

public struct ClipboardPreviewItemView: View {
    @ObservedObject public var viewModel: ClipboardHistoryViewModel
    public let item: ClipboardItem

    private static let previewDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = .autoupdatingCurrent
        return formatter
    }()

    @State private var fullImage: NSImage?
    @State private var imageFailed = false
    private let initialOCRState: ClipboardOCRPreviewState
    private let onOpenLarge: ((ClipboardOCRPreviewState) -> Void)?
    @State private var ocr: ClipboardOCRPreviewState
    @State private var ocrFailed = false
    @State private var ocrCopied = false

    public init(viewModel: ClipboardHistoryViewModel, item: ClipboardItem) {
        self.init(viewModel: viewModel, item: item, initialOCRState: ClipboardOCRPreviewState(), onOpenLarge: nil)
    }

    init(
        viewModel: ClipboardHistoryViewModel,
        item: ClipboardItem,
        initialOCRState: ClipboardOCRPreviewState,
        onOpenLarge: ((ClipboardOCRPreviewState) -> Void)?
    ) {
        self.viewModel = viewModel
        self.item = item
        self.initialOCRState = initialOCRState
        self.onOpenLarge = onOpenLarge
        self._ocr = State(initialValue: initialOCRState)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerBar

            mainContentCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            metadataCard
        }
        .task(id: item.id) {
            imageFailed = false
            fullImage = nil
            ocr = initialOCRState
            ocrFailed = false
            ocrCopied = false
            guard item.contentType == .image else { return }
            fullImage = await viewModel.fullImage(for: item)
            if fullImage == nil {
                imageFailed = true
            }
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(spacing: 4) {
                Image(skeyIcon: contentTypeIcon, size: 16)
                Text(contentTypeLabel)
                    .font(.system(size: 11, weight: .medium))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color(nsColor: .quaternaryLabelColor).opacity(0.3))
            .foregroundColor(.secondary)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Color(nsColor: .separatorColor).opacity(0.4), lineWidth: 1)
            )

            if let hexColor = detectedHexColor {
                HStack(spacing: 4) {
                    Circle()
                        .fill(hexColor)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().stroke(Color.white.opacity(0.4), lineWidth: 1))
                    Text(item.previewText.trimmingCharacters(in: .whitespacesAndNewlines))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(nsColor: .quaternaryLabelColor).opacity(0.2))
                .clipShape(Capsule())
            }

            Spacer()

            if let stats = contentStats {
                Text(stats)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundColor(.secondary)
            }

            if item.contentType == .image, item.hasFullPayload, let onOpenLarge {
                Button {
                    onOpenLarge(ocr)
                } label: {
                    SKeyIconLabel(L10n("preview.action.openLarge"), icon: "arrow.up.left.and.arrow.down.right")
                }
                .buttonStyle(SKeyButtonStyle(.secondary))
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Main Content Canvas

    private var mainContentCanvas: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(nsColor: .textBackgroundColor).opacity(0.6))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color(nsColor: .separatorColor).opacity(0.35), lineWidth: 1)
                )

            Group {
                if item.contentType == .image {
                    imagePreview
                } else {
                    textPreview
                }
            }
            .padding(12)
        }
    }

    // MARK: - Image Preview

    @ViewBuilder
    private var imagePreview: some View {
        if let fullImage {
            VStack(spacing: 8) {
                if ocr.mode == .transcript {
                    ocrTextPreview
                } else {
                    imageCanvas(fullImage)

                    if ocr.mode == .selection {
                        Text(ocrStatus ?? L10n("preview.action.ocrSelectHint"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                ocrToolbar(image: fullImage)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task(id: ocr.mode != .image) {
                if ocr.mode != .image { await recognizeImageText() }
            }
        } else if imageFailed {
            VStack(spacing: 8) {
                Image(skeyIcon: "photo.badge.exclamationmark", size: 22)
                    .foregroundColor(.secondary)
                Text(L10n(.previewImageFailed))
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ProgressView()
                .controlSize(.small)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func imageCanvas(_ image: NSImage) -> some View {
        GeometryReader { geometry in
            let size = image.size
            let scale = min(geometry.size.width / max(size.width, 1), geometry.size.height / max(size.height, 1))
            let fittedSize = CGSize(width: size.width * scale, height: size.height * scale)

            Image(nsImage: image)
                .resizable()
                .frame(width: fittedSize.width, height: fittedSize.height)
                .overlay {
                    if ocr.mode == .selection, let ocrLines = ocr.lines, !ocrLines.isEmpty {
                        OCRImageSelection(
                            lines: ocrLines,
                            selection: $ocr.selection,
                            onSelectionChanged: { ocrCopied = false }
                        )
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func ocrToolbar(image: NSImage) -> some View {
        HStack(spacing: 8) {
            if ocr.mode == .image {
                Text("\(Int(image.size.width)) × \(Int(image.size.height)) px")
                    .font(.system(size: 11, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            } else {
                Button {
                    ocr.mode = .image
                    ocr.selection = [:]
                    ocrCopied = false
                } label: {
                    Image(skeyIcon: "xmark.circle.fill", size: 16)
                }
                .buttonStyle(SKeyButtonStyle(.secondary, isSquare: true))
                .help(L10n("preview.action.ocrShowImage"))
                .accessibilityLabel(L10n("preview.action.ocrShowImage"))
            }

            Spacer(minLength: 0)

            Button {
                ocr.mode = ocr.mode == .transcript ? .selection : .transcript
                ocrCopied = false
            } label: {
                switch ocr.mode {
                case .image:
                    SKeyIconLabel(L10n("preview.action.ocrRead"), icon: "text.viewfinder")
                case .selection:
                    SKeyIconLabel(L10n("preview.action.ocrShowText"), icon: "text.alignleft")
                case .transcript:
                    SKeyIconLabel(L10n("preview.action.ocrSelectOnImage"), icon: "text.viewfinder")
                }
            }
            .buttonStyle(SKeyButtonStyle(.secondary))

            if ocr.mode != .image, let ocrLines = ocr.lines, !ocrLines.isEmpty {
                let text = ocrLines.enumerated().compactMap { index, line -> String? in
                    if ocr.mode == .transcript { return line.text }
                    return ocr.selection[index].map { line.text(in: $0) }
                }.joined(separator: "\n")
                Button {
                    copyRecognizedText(text)
                } label: {
                    SKeyIconLabel(
                        ocrCopied ? L10n("preview.action.ocrCopied") : L10n(
                            ocr.mode == .selection ? "preview.action.ocrCopySelection" : "preview.action.copyOCR"
                        ),
                        icon: ocrCopied ? "checkmark" : "doc.on.doc"
                    )
                }
                .buttonStyle(SKeyButtonStyle(.primary))
                .disabled(text.isEmpty)
            }
        }
    }

    private var ocrStatus: String? {
        if ocrFailed { return L10n("preview.action.ocrFailed") }
        guard let ocrLines = ocr.lines else { return L10n("preview.action.ocrReading") }
        return ocrLines.isEmpty ? L10n("preview.action.ocrEmpty") : nil
    }

    @ViewBuilder
    private var ocrTextPreview: some View {
        if let ocrStatus {
            VStack(spacing: 8) {
                if ocr.lines == nil && !ocrFailed {
                    ProgressView().controlSize(.small)
                }
                Text(ocrStatus)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let ocrLines = ocr.lines {
            ScrollView {
                Text(ocrLines.map(\.text).joined(separator: "\n"))
                    .font(.system(size: 13))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: - Text Preview

    @ViewBuilder
    private var textPreview: some View {
        let rawText = (item.textContent ?? item.previewText)
            .replacingOccurrences(of: "^\\s+", with: "", options: .regularExpression)

        if rawText.count >= ClipboardPopupUI.largeTextThreshold {
            LargeTextPreviewView(text: rawText)
                .id("textpreview-\(item.id)")
        } else {
            ScrollView {
                if let attributed = try? AttributedString(markdown: rawText, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
                    Text(attributed)
                        .font(.system(size: 13, design: isLikelyCode(rawText) ? .monospaced : .default))
                        .foregroundColor(.primary)
                        .lineSpacing(3.5)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                } else {
                    Text(rawText)
                        .font(.system(size: 13, design: isLikelyCode(rawText) ? .monospaced : .default))
                        .foregroundColor(.primary)
                        .lineSpacing(3.5)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }
        }
    }

    // MARK: - Metadata Card

    private var metadataCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if let bundleID = item.sourceBundleID {
                    if let icon = viewModel.appIcon(for: bundleID) {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 16, height: 16)
                            .clipShape(RoundedRectangle(cornerRadius: 3.5))
                    }
                    if let name = viewModel.appName(for: bundleID) {
                        Text(name)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                } else {
                    Image(skeyIcon: "app.dashed", size: 17)
                        .foregroundColor(.secondary)
                    Text(L10n(.previewUnknownApp))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }

                Spacer()

                HStack(spacing: 4) {
                    Image(skeyIcon: "doc.on.doc", size: 16)
                    Text("\(item.copyCount)")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                }
                .foregroundColor(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(nsColor: .quaternaryLabelColor).opacity(0.15))
                .clipShape(Capsule())
            }

            Divider().opacity(0.75)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n(.previewFirstCopyTime))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Text(formatDate(item.firstCopiedAt))
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundColor(.primary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(L10n(.previewLastCopyTime))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Text(formatDate(item.capturedAt))
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundColor(.primary)
                }
            }

            Divider().opacity(0.75)

            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    kbdBadge("⌥P")
                    Text(L10n(.previewShortcutPin))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }

                Spacer()

                HStack(spacing: 4) {
                    kbdBadge("⌥⌫")
                    Text(L10n(.previewShortcutDelete))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(12)
        .skeyCard()
    }

    private func kbdBadge(_ text: String) -> some View {
        KeyCapBadge(text)
    }

    private var contentTypeIcon: String {
        switch item.contentType {
        case .image: return "photo"
        case .fileReference: return "doc.text"
        default:
            if detectedHexColor != nil {
                return "paintpalette"
            }
            let text = item.previewText
            if text.hasPrefix("http://") || text.hasPrefix("https://") {
                return "link"
            }
            if isLikelyCode(text) {
                return "curlybraces"
            }
            return item.contentType == .richText ? "text.badge.plus" : "text.alignleft"
        }
    }

    private var contentTypeLabel: String {
        switch item.contentType {
        case .image: return L10n(.previewImage)
        case .fileReference: return L10n(.previewFile)
        default:
            if detectedHexColor != nil {
                return L10n(.previewColor)
            }
            let text = item.previewText
            if text.hasPrefix("http://") || text.hasPrefix("https://") {
                return L10n(.previewLink)
            }
            if isLikelyCode(text) {
                return L10n(.previewCode)
            }
            return item.contentType == .richText ? L10n(.previewRichText) : L10n(.previewText)
        }
    }

    private var contentStats: String? {
        if item.contentType == .image { return nil }
        let text = item.textContent ?? item.previewText
        let charCount = text.count
        let wordCount = text.split { $0.isWhitespace || $0.isNewline }.count
        if charCount > 0 {
            return String(format: L10n("preview.stats"), wordCount, charCount)
        }
        return nil
    }

    private var detectedHexColor: Color? {
        let trimmed = item.previewText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("#"), trimmed.count == 7 || trimmed.count == 9 else { return nil }
        let scanner = Scanner(string: String(trimmed.dropFirst()))
        var hexNumber: UInt64 = 0
        if scanner.scanHexInt64(&hexNumber) {
            let r = Double((hexNumber & 0xff0000) >> 16) / 255
            let g = Double((hexNumber & 0x00ff00) >> 8) / 255
            let b = Double(hexNumber & 0x0000ff) / 255
            return Color(red: r, green: g, blue: b)
        }
        return nil
    }

    private func formatDate(_ date: Date) -> String {
        Self.previewDateFormatter.string(from: date)
    }

    private func isLikelyCode(_ text: String) -> Bool {
        let codeIndicators = ["func ", "let ", "var ", "import ", "const ", "class ", "def ", "return ", "{", "}", ";", "=>", "struct "]
        return codeIndicators.contains(where: { text.contains($0) })
    }

    private func recognizeImageText() async {
        guard ocr.lines == nil else { return }
        ocrFailed = false
        guard let data = await viewModel.store.loadPayloadData(for: item) else {
            if !Task.isCancelled { ocrFailed = true }
            return
        }
        guard !Task.isCancelled else { return }

        let result = await Task.detached(priority: .userInitiated) {
            try ClipboardOCRService.recognizeLines(from: data)
        }.result
        guard !Task.isCancelled else { return }

        switch result {
        case .success(let lines):
            ocr.lines = lines
        case .failure:
            ocrFailed = true
        }
    }

    private func copyRecognizedText(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        if let bundleID = Bundle.main.bundleIdentifier {
            NSPasteboard.general.setString(bundleID, forType: NSPasteboard.PasteboardType("org.nspasteboard.source"))
        }
        ocrCopied = true
    }
}


private struct OCRImageSelection: View {
    let lines: [ClipboardOCRService.Line]
    @Binding var selection: [Int: Range<Int>]
    let onSelectionChanged: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let rects = lines.map { line in
                CGRect(
                    x: line.bounds.minX * geometry.size.width,
                    y: (1 - line.bounds.maxY) * geometry.size.height,
                    width: line.bounds.width * geometry.size.width,
                    height: line.bounds.height * geometry.size.height
                )
            }

            ZStack {
                ForEach(rects.indices, id: \.self) { index in
                    let rect = rects[index]
                    RoundedRectangle(cornerRadius: 2)
                        .strokeBorder(SKeyTheme.accent.opacity(0.48), lineWidth: 1)
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)

                    if let offsets = selection[index] {
                        let carets = lines[index].carets
                        let firstX = carets[offsets.lowerBound] * geometry.size.width
                        let lastX = carets[offsets.upperBound] * geometry.size.width
                        Rectangle()
                            .fill(SKeyTheme.accent.opacity(0.40))
                            .frame(width: abs(lastX - firstX), height: rect.height)
                            .position(x: (firstX + lastX) / 2, y: rect.midY)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    updateSelection(drag, rects: rects, width: geometry.size.width)
                }
                .onEnded { drag in
                    updateSelection(drag, rects: rects, width: geometry.size.width)
                })
            .accessibilityHidden(true)
        }
    }

    private func updateSelection(_ drag: DragGesture.Value, rects: [CGRect], width: CGFloat) {
        guard width > 0, let anchor = rects.indices.first(where: {
            rects[$0].insetBy(dx: -6, dy: -4).contains(drag.startLocation)
        }) else {
            selection = [:]
            onSelectionChanged()
            return
        }

        if hypot(drag.translation.width, drag.translation.height) < 3 {
            selection = [anchor: 0..<(lines[anchor].carets.count - 1)]
            onSelectionChanged()
            return
        }

        let end = rects.indices.min {
            distance(from: drag.location, to: rects[$0]) < distance(from: drag.location, to: rects[$1])
        } ?? anchor
        let anchorOffset = nearestCaret(in: anchor, to: drag.startLocation.x / width)
        let endOffset = nearestCaret(in: end, to: drag.location.x / width)
        let first = min(anchor, end)
        let last = max(anchor, end)
        let startOffset = anchor == end ? min(anchorOffset, endOffset) : anchor < end ? anchorOffset : endOffset
        let stopOffset = anchor == end ? max(anchorOffset, endOffset) : anchor < end ? endOffset : anchorOffset

        var ranges: [Int: Range<Int>] = [:]
        for index in first...last {
            let lower = index == first ? startOffset : 0
            let upper = index == last ? stopOffset : lines[index].carets.count - 1
            if lower < upper { ranges[index] = lower..<upper }
        }
        selection = ranges
        onSelectionChanged()
    }

    private func nearestCaret(in line: Int, to x: CGFloat) -> Int {
        let carets = lines[line].carets
        return carets.indices.min { abs(carets[$0] - x) < abs(carets[$1] - x) } ?? 0
    }

    private func distance(from point: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = max(0, rect.minX - point.x, point.x - rect.maxX)
        let dy = max(0, rect.minY - point.y, point.y - rect.maxY)
        return dx * dx + dy * dy
    }
}
