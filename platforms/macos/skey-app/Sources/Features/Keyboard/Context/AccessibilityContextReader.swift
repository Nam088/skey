import AppKit
import ApplicationServices
import Carbon
import CoreGraphics
import Foundation

// MARK: - AccessibilityContextReader

/// Reads and manipulates text in the currently focused UI element using the macOS Accessibility API.
/// 100% crash-proof with stack allocation, CFTypeID validation, and Unicode boundary handling.
public final class AccessibilityContextReader {
    public static let shared = AccessibilityContextReader()

    private init() {}

    private static var spotlightCacheTime: CFAbsoluteTime = 0
    private static var spotlightCacheValue: Bool = false
    private static var spotlightCacheLock = os_unfair_lock()

    public static func invalidateSpotlightCache() {
        os_unfair_lock_lock(&spotlightCacheLock)
        spotlightCacheTime = 0
        os_unfair_lock_unlock(&spotlightCacheLock)
    }

    /// Checks if Spotlight's search window is currently focused using direct AX detection
    /// (with CGWindowList fallback). Uses 50ms TTL cache invalidated on focus/navigation events.
    public static func isSpotlightActive() -> Bool {
        let now = CFAbsoluteTimeGetCurrent()
        os_unfair_lock_lock(&spotlightCacheLock)
        if now - spotlightCacheTime < 0.05 {
            let val = spotlightCacheValue
            os_unfair_lock_unlock(&spotlightCacheLock)
            return val
        }
        os_unfair_lock_unlock(&spotlightCacheLock)

        let active = detectSpotlightActive()
        os_unfair_lock_lock(&spotlightCacheLock)
        spotlightCacheTime = now
        spotlightCacheValue = active
        os_unfair_lock_unlock(&spotlightCacheLock)
        return active
    }

    private static func detectSpotlightActive() -> Bool {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.05)
        var focusedAppVal: AnyObject?
        if AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedApplicationAttribute as CFString,
            &focusedAppVal
        ) == .success,
        let appElem = focusedAppVal,
        CFGetTypeID(appElem) == AXUIElementGetTypeID() {
            var pid: pid_t = 0
            // swiftlint:disable:next force_cast
            if AXUIElementGetPid((appElem as! AXUIElement), &pid) == .success, pid > 0 {
                return NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.apple.Spotlight"
            }
        }
        return checkSpotlightWindow()
    }

    private static func checkSpotlightWindow() -> Bool {
        guard let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        for w in windowList {
            let owner = w[kCGWindowOwnerName as String] as? String ?? ""
            let layer = w[kCGWindowLayer as String] as? Int ?? 0
            if owner == "Spotlight" && layer > 0,
               let bounds = w[kCGWindowBounds as String] as? [String: Any],
               let width = bounds["Width"] as? CGFloat,
               let height = bounds["Height"] as? CGFloat,
               width > 100 && height > 20 {
                return true
            }
        }
        return false
    }

    /// Returns true if the currently focused UI element has an active text selection
    /// (e.g. Chrome Omnibox / Safari Address Bar inline autocomplete suggestion).
    public func hasActiveSelection() -> Bool {
        guard let axElement = getFocusedElement(isSpotlight: false) else { return false }
        guard let range = getSelectedRange(for: axElement) else { return false }
        return range.length > 0
    }

    /// Directly replaces `backspaces` characters preceding the cursor with `text` via Accessibility API.
    /// Exclusively applies to Spotlight overlay search field.
    /// Returns true if successful, allowing callers to bypass synthetic CGEvent backspaces completely.
    public func replaceTextViaAX(backspaces: Int, text: String) -> Bool {
        guard let axElem = getFocusedElement(isSpotlight: true) else {
            return false
        }

        var rangeVal: AnyObject?
        guard AXUIElementCopyAttributeValue(axElem, kAXSelectedTextRangeAttribute as CFString, &rangeVal) == .success,
              let val = rangeVal, CFGetTypeID(val) == AXValueGetTypeID() else {
            return false
        }
        var currentRange = CFRange(location: 0, length: 0)
        // swiftlint:disable:next force_cast
        guard AXValueGetValue((val as! AXValue), .cfRange, &currentRange) else {
            return false
        }

        let actualBackspaces = min(backspaces, currentRange.location)
        let replaceLoc = currentRange.location - actualBackspaces
        let replaceLen = actualBackspaces + currentRange.length
        var targetRange = CFRange(location: replaceLoc, length: replaceLen)

        guard let targetVal = AXValueCreate(.cfRange, &targetRange) else { return false }
        guard AXUIElementSetAttributeValue(axElem, kAXSelectedTextRangeAttribute as CFString, targetVal) == .success else {
            return false
        }

        guard AXUIElementSetAttributeValue(axElem, kAXSelectedTextAttribute as CFString, text as CFTypeRef) == .success else {
            return false
        }

        var newCaret = CFRange(location: replaceLoc + text.utf16.count, length: 0)
        if let caretVal = AXValueCreate(.cfRange, &newCaret) {
            _ = AXUIElementSetAttributeValue(axElem, kAXSelectedTextRangeAttribute as CFString, caretVal)
        }

        return true
    }

    /// Extracts the word immediately preceding the cursor in the currently focused UI element.
    public func getPrecedingWord() -> String? {
        guard let axElement = getFocusedElement() else {
            return nil
        }

        // Fast Role validation: Strictly require recognized editable text roles
        var roleVal: AnyObject?
        if AXUIElementCopyAttributeValue(axElement, kAXRoleAttribute as CFString, &roleVal) == .success,
           let role = roleVal as? String {
            let validEditableRoles: Set<String> = [
                kAXTextFieldRole as String,
                kAXTextAreaRole as String,
                "AXSearchField",
                "AXComboBox"
            ]
            if !validEditableRoles.contains(role) {
                return nil
            }
        }

        // 1. Must have a valid SelectedTextRange with a caret (length == 0 and location > 0)
        guard let range = getSelectedRange(for: axElement),
              range.length == 0,
              range.location > 0 else {
            return nil
        }

        // 2. kAXValueAttribute is the source of truth when readable. Chromium web apps
        // (e.g. Zalo chat) can report a phantom word through the parameterized string
        // attribute while the field's value is empty; trusting the value blocks that.
        var valueAttr: AnyObject?
        if AXUIElementCopyAttributeValue(axElement, kAXValueAttribute as CFString, &valueAttr) == .success {
            let fullText = valueAttr as? String ?? ""
            let location = min(range.location, fullText.utf16.count)
            let prefixIndex = fullText.utf16.index(fullText.utf16.startIndex, offsetBy: location, limitedBy: fullText.utf16.endIndex) ?? fullText.utf16.endIndex
            let prefixString = String(fullText.utf16[..<prefixIndex]) ?? ""
            return extractLastWord(from: prefixString)
        }

        // 3. Fallback for elements without a value attribute:
        // Parameterized attribute kAXStringForRangeParameterizedAttribute.
        // Skipped in web browsers: Chromium reports stale/phantom text through it
        // for focusable non-editable elements (e.g. Zalo's richInput div), which
        // is the phantom-word source. Native apps keep the fallback.
        if AppFocusObserver.shared.currentCategory != .webBrowser {
            let readLen = min(range.location, 30)
            let startLoc = range.location - readLen
            var readRange = CFRange(location: startLoc, length: readLen)

            if let rangeValue = AXValueCreate(.cfRange, &readRange) {
                var stringVal: AnyObject?
                let paramErr = AXUIElementCopyParameterizedAttributeValue(
                    axElement,
                    kAXStringForRangeParameterizedAttribute as CFString,
                    rangeValue,
                    &stringVal
                )
                if paramErr == .success, let text = stringVal as? String, !text.isEmpty {
                    return extractLastWord(from: text)
                }
            }
        }

        return nil
    }

    // MARK: - Focused Element Resolution

    public func getFocusedElement(isSpotlight: Bool? = nil) -> AXUIElement? {
        let spotActive = isSpotlight ?? Self.isSpotlightActive()
        let pid: pid_t
        if spotActive {
            let spotApps = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Spotlight")
            pid = spotApps.first?.processIdentifier ?? 0
        } else {
            let obsPID = AppFocusObserver.shared.currentPID
            pid = obsPID > 0 ? obsPID : (NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0)
        }

        if pid > 0 {
            let appElement = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(appElement, 0.05)
            var focusedVal: AnyObject?
            if AXUIElementCopyAttributeValue(
                appElement,
                kAXFocusedUIElementAttribute as CFString,
                &focusedVal
            ) == .success,
            let element = focusedVal,
            CFGetTypeID(element) == AXUIElementGetTypeID() {
                // swiftlint:disable:next force_cast
                let axElement = (element as! AXUIElement)
                AXUIElementSetMessagingTimeout(axElement, 0.05)
                return axElement
            }
        }

        // Fallback: SystemWide query
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.05)
        var directVal: AnyObject?
        if AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &directVal
        ) == .success,
        let element = directVal,
        CFGetTypeID(element) == AXUIElementGetTypeID() {
            // swiftlint:disable:next force_cast
            let axElement = (element as! AXUIElement)
            AXUIElementSetMessagingTimeout(axElement, 0.05)
            return axElement
        }

        return nil
    }

    public func getSelectedRange(for element: AXUIElement) -> CFRange? {
        var rangeVal: AnyObject?
        if AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeVal) == .success,
           let axValue = rangeVal,
           CFGetTypeID(axValue) == AXValueGetTypeID() {
            var range = CFRange(location: 0, length: 0)
            // swiftlint:disable:next force_cast
            if AXValueGetValue((axValue as! AXValue), .cfRange, &range) {
                return range
            }
        }
        return nil
    }

    /// Extracts the contiguous non-whitespace word characters from the end of the text.
    private func extractLastWord(from text: String) -> String? {
        guard let lastChar = text.last, !isWordBoundary(lastChar) else {
            return nil
        }

        var wordScalars: [Unicode.Scalar] = []
        wordScalars.reserveCapacity(16)

        for scalar in text.unicodeScalars.reversed() {
            let char = Character(scalar)
            if isWordBoundary(char) {
                break
            }
            wordScalars.append(scalar)
            if wordScalars.count >= 15 {
                break
            }
        }

        guard !wordScalars.isEmpty else { return nil }
        return String(String.UnicodeScalarView(wordScalars.reversed()))
    }

    /// High-performance inline character classifier for word boundaries.
    @inline(__always)
    private func isWordBoundary(_ char: Character) -> Bool {
        if char.isWhitespace || char.isPunctuation || char.isNewline {
            return true
        }
        guard let scalar = char.unicodeScalars.first, char.unicodeScalars.count == 1 else {
            return false
        }
        let val = scalar.value
        return val == 0x00A0 || val == 0x200B || val == 0x200C || val == 0x200D || val == 0xFEFF
    }
}
