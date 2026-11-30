import AppKit
import Carbon
import Foundation

// MARK: - ClipboardFeature

/// Feature module providing Maccy/Raycast-like Clipboard History management with Floating Popup
public final class ClipboardFeature: NSObject, Feature {
    public static let shared = ClipboardFeature()

    public let id = "com.nam088.skey.feature.clipboard"
    public var name: String { L10n(.clipboardMenu) }

    public var isEnabled: Bool { AppSettings.shared.clipboard.isEnabled }

    public let store: ClipboardStore
    private let monitor = ClipboardMonitor.shared
    public private(set) var popupController: ClipboardHistoryPopupController?
    private var isPausedState = false

    public override init() {
        self.store = ClipboardStore()
        super.init()
    }

    // MARK: - Feature Lifecycle

    public func start() {
        guard isEnabled else { return }

        // Setup Popup Controller on MainActor
        MainActor.assumeIsolated {
            self.popupController = ClipboardHistoryPopupController(
                store: store,
                onPasteSelection: { [weak self] items, asPlainText in
                    self?.handlePaste(items: items, asPlainText: asPlainText)
                }
            )
        }

        // Start background pasteboard monitor
        monitor.startMonitoring { [weak self] captured in
            guard let self else { return }
            Task {
                try? await self.store.capture(captured)
            }
        }

        skeyLog("ClipboardFeature started with Floating Popup UI", category: .clipboard)
    }

    public func stop() {
        monitor.stopMonitoring()
        MainActor.assumeIsolated {
            self.popupController?.close()
        }
        skeyLog("ClipboardFeature stopped", category: .clipboard)
    }

    // MARK: - Public Actions

    public func togglePopup(relativeTo button: NSStatusBarButton? = nil) {
        guard isEnabled else { return }
        MainActor.assumeIsolated {
            self.popupController?.handleShortcutTrigger(relativeTo: button)
        }
    }

    public func showPopup(relativeTo button: NSStatusBarButton? = nil) {
        guard isEnabled else { return }
        MainActor.assumeIsolated {
            self.popupController?.show(relativeTo: button)
        }
    }

    public func hidePopup() {
        MainActor.assumeIsolated {
            self.popupController?.close()
        }
    }

    // MARK: - Paste Handler

    private func handlePaste(items: [ClipboardItem], asPlainText: Bool) {
        guard !items.isEmpty else { return }
        let effectivePlainText = asPlainText || AppSettings.shared.clipboard.pasteAsPlainText
        let shouldAutoPaste = AppSettings.shared.clipboard.autoPaste

        Task {
            if items.count == 1, let item = items.first {
                let payload = await store.loadPayloadData(for: item)
                await MainActor.run {
                    ClipboardMonitor.copyToPasteboard(item, payloadData: payload, asPlainText: effectivePlainText)
                    if shouldAutoPaste {
                        self.triggerSystemPaste()
                    }
                }
            } else {
                // Multi-item Paste Stack: concatenate text
                let combinedText = items.compactMap { $0.textContent ?? $0.previewText }.joined(separator: "\n")
                await MainActor.run {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(combinedText, forType: .string)
                    if shouldAutoPaste {
                        self.triggerSystemPaste()
                    }
                }
            }
        }
    }

    private func triggerSystemPaste() {
        let vKeyCode = Self.resolveVirtualKeyCode(for: "v") ?? KeyConstants.kVK_ANSI_V
        // Short delay to allow target application to regain active window focus
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
            source.setLocalEventsFilterDuringSuppressionState([.permitLocalMouseEvents, .permitLocalKeyboardEvents], state: .eventSuppressionStateSuppressionInterval)

            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
            let keyUp   = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)

            keyDown?.flags = .maskCommand
            keyUp?.flags = []

            keyDown?.setIntegerValueField(.eventSourceUserData, value: KeyConstants.eventMarker)
            keyUp?.setIntegerValueField(.eventSourceUserData, value: KeyConstants.eventMarker)

            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    }

    private static func resolveVirtualKeyCode(for targetChar: Character) -> CGKeyCode? {
        guard let inputSource = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let layoutDataRef = TISGetInputSourceProperty(inputSource, kTISPropertyUnicodeKeyLayoutData) else {
            return nil
        }
        let layoutData = unsafeBitCast(layoutDataRef, to: CFData.self)
        guard let dataPtr = CFDataGetBytePtr(layoutData) else { return nil }
        let keyboardLayout = UnsafePointer<UCKeyboardLayout>(OpaquePointer(dataPtr))
        let target = String(targetChar).lowercased()

        var deadKeyState: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 4)
        var actualLength: Int = 0

        for keyCode in UInt16(0)...UInt16(127) {
            deadKeyState = 0
            let status = UCKeyTranslate(
                keyboardLayout,
                keyCode,
                UInt16(kUCKeyActionDisplay),
                0,
                UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState,
                chars.count,
                &actualLength,
                &chars
            )
            if status == noErr, actualLength > 0 {
                let str = String(utf16CodeUnits: chars, count: actualLength).lowercased()
                if str == target {
                    return CGKeyCode(keyCode)
                }
            }
        }
        return nil
    }

    // MARK: - Menu Builder

    public func buildMenuItems() -> [NSMenuItem] {
        var items: [NSMenuItem] = []

        let cbShortcut = AppSettings.shared.shortcuts.clipboardShortcut
        let openPopupItem = NSMenuItem(
            title: "\(L10n(.clipboardMenu)) (\(cbShortcut.displayString))",
            action: #selector(openClipboardPopupClicked),
            keyEquivalent: cbShortcut.keyEquivalent
        )
        openPopupItem.keyEquivalentModifierMask = cbShortcut.keyEquivalentModifierMask
        openPopupItem.target = self
        items.append(openPopupItem)

        let pauseTitle = L10n(isPausedState ? "clipboard.menu.resume" : "clipboard.menu.pause")
        let pauseItem = NSMenuItem(
            title: pauseTitle,
            action: #selector(togglePauseClicked),
            keyEquivalent: ""
        )
        pauseItem.target = self
        items.append(pauseItem)

        let ignoreNextItem = NSMenuItem(
            title: L10n("clipboard.menu.ignoreNext"),
            action: #selector(ignoreNextCopyClicked),
            keyEquivalent: ""
        )
        ignoreNextItem.target = self
        items.append(ignoreNextItem)

        return items
    }

    @objc public func openClipboardPopupClicked() {
        togglePopup()
    }

    @objc public func togglePauseClicked() {
        isPausedState.toggle()
        let paused = isPausedState
        Task {
            await store.setPaused(paused)
        }
    }

    @objc public func ignoreNextCopyClicked() {
        Task {
            await store.ignoreNextCopy()
        }
    }
}
