import AppKit
import SwiftUI

// MARK: - ShortcutRecorderView

public struct ShortcutRecorderView: View {
    @Binding public var shortcut: KeyShortcut
    public var onShortcutChanged: ((KeyShortcut) -> Void)?

    @State private var isRecording: Bool = false
    @State private var liveModifiers: ShortcutModifiers = []
    @State private var eventMonitor: Any? = nil
    @State private var peakModifierChord: ShortcutModifiers = []
    @State private var isHovered: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        shortcut: Binding<KeyShortcut>,
        onShortcutChanged: ((KeyShortcut) -> Void)? = nil
    ) {
        self._shortcut = shortcut
        self.onShortcutChanged = onShortcutChanged
    }

    public var body: some View {
        Button {
            if !isRecording {
                startRecording()
            }
        } label: {
            HStack(spacing: 8) {
                if isRecording {
                    // Recording Active State
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 8, height: 8)

                        if liveModifiers.isEmpty {
                            Text(L10n("shortcut.recording.prompt"))
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(.primary)
                        } else {
                            HStack(spacing: 4) {
                                ForEach(liveModifiers.symbolList, id: \.self) { symbol in
                                    KeyCapBadge(symbol, isHighlighted: true)
                                }
                                Text("...")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(SKeyTheme.accent)
                            }
                        }

                        Spacer(minLength: 4)

                        Button {
                            stopRecording()
                        } label: {
                            Image(skeyIcon: "xmark.circle.fill", size: 16)
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help(L10n("common.cancel"))
                    }
                    .frame(minWidth: 155)
                } else {
                    // Resting State with KeyCaps
                    HStack(spacing: 4) {
                        ForEach(shortcut.keycapSymbols, id: \.self) { symbol in
                            KeyCapBadge(symbol)
                        }

                        if isHovered {
                            Image(skeyIcon: "pencil", size: 16)
                                .foregroundColor(SKeyTheme.accent)
                                .transition(.opacity)
                        }
                    }
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .skeyField(isFocused: isRecording)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.15)) {
                isHovered = hovering
            }
        }
        .help(isRecording ? L10n("shortcut.pressEscToCancel") : L10n("shortcut.clickToRecord"))
        .onDisappear {
            stopRecording()
        }
    }

    // MARK: - Recording Actions

    private func startRecording() {
        guard !isRecording else { return }
        isRecording = true
        liveModifiers = []
        peakModifierChord = []

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            return self.handleRecordingEvent(event)
        }
    }

    private func stopRecording() {
        isRecording = false
        liveModifiers = []
        peakModifierChord = []
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    private func handleRecordingEvent(_ event: NSEvent) -> NSEvent? {
        let mods = ShortcutModifiers(nsFlags: event.modifierFlags)

        // 1. Escape without modifiers cancels recording
        if event.type == .keyDown && event.keyCode == KeyConstants.kVK_Escape && mods.isEmpty {
            stopRecording()
            return nil
        }

        // 2. Flags Changed (Modifier keys held/released)
        if event.type == .flagsChanged {
            liveModifiers = mods

            if !mods.isEmpty {
                // Accumulate any modifier pressed in this chord (e.g. Option, then Shift)
                peakModifierChord.formUnion(mods)
            } else if !peakModifierChord.isEmpty {
                // All modifiers were released without a standard key -> Modifier-only chord!
                let count = peakModifierChord.symbolList.count
                if count >= 2 {
                    let newShortcut = KeyShortcut(keyCode: nil, modifiers: peakModifierChord)
                    self.shortcut = newShortcut
                    self.onShortcutChanged?(newShortcut)
                    stopRecording()
                    return nil
                }
                peakModifierChord = []
            }
            return nil
        }

        // 3. Key Down
        if event.type == .keyDown {
            peakModifierChord = []
            let keyCode = event.keyCode

            let isFunctionKey = KeyCodeHelper.isFunctionKey(keyCode)
            if !mods.isEmpty || isFunctionKey {
                let newShortcut = KeyShortcut(keyCode: keyCode, modifiers: mods)
                self.shortcut = newShortcut
                self.onShortcutChanged?(newShortcut)
                stopRecording()
                return nil
            }
        }

        return nil
    }
}

// MARK: - ShortcutPickerView

public struct ShortcutPickerView: View {
    @Binding public var preset: String
    @Binding public var shortcut: KeyShortcut
    public let presets: [ShortcutPresetItem]
    public var target: ShortcutSettings.ShortcutTarget?

    @ObservedObject private var shortcutSettings = AppSettings.shared.shortcuts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        preset: Binding<String>,
        shortcut: Binding<KeyShortcut>,
        presets: [ShortcutPresetItem],
        target: ShortcutSettings.ShortcutTarget? = nil
    ) {
        self._preset = preset
        self._shortcut = shortcut
        self.presets = presets
        self.target = target
    }

    private var conflictTarget: ShortcutSettings.ShortcutTarget? {
        guard let target else { return nil }
        return shortcutSettings.findConflict(for: shortcut, excluding: target)
    }

    public var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 8) {
                // 1. Interactive Modern Shortcut Recorder Field
                ShortcutRecorderView(
                    shortcut: Binding(
                        get: { shortcut },
                        set: { newShortcut in
                            shortcut = newShortcut
                            if let matched = presets.first(where: { $0.shortcut == newShortcut }) {
                                preset = matched.id
                            } else {
                                preset = "custom"
                            }
                        }
                    )
                )

                // 2. Preset Menu Button (Compact Popover Menu with Presets)
                Menu {
                    Section(L10n("shortcut.presets")) {
                        ForEach(presets) { p in
                            Button {
                                preset = p.id
                                shortcut = p.shortcut
                            } label: {
                                if shortcut == p.shortcut {
                                    SKeyIconLabel(p.name, icon: "checkmark")
                                } else {
                                    Text(p.name)
                                }
                            }
                        }
                    }

                    if let target = target, !shortcutSettings.isDefault(for: target) {
                        Divider().opacity(0.75)
                        Button {
                            withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion)) {
                                shortcutSettings.resetToDefault(for: target)
                                preset = shortcutSettings.defaultPresetId(for: target)
                                shortcut = shortcutSettings.defaultShortcut(for: target)
                            }
                        } label: {
                            SKeyIconLabel(L10n("shortcut.resetToDefault"), icon: "arrow.counterclockwise")
                        }
                    }
                } label: {
                    Image(skeyIcon: "ellipsis.circle", size: 16)
                        .foregroundColor(.primary.opacity(0.75))
                        .frame(width: 30, height: 30)
                        .skeyField()
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(L10n("shortcut.presets"))

                // 3. Quick Reset Button (Visible when customized away from default)
                if let target = target, !shortcutSettings.isDefault(for: target) {
                    Button {
                        withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion)) {
                            shortcutSettings.resetToDefault(for: target)
                            preset = shortcutSettings.defaultPresetId(for: target)
                            shortcut = shortcutSettings.defaultShortcut(for: target)
                        }
                    } label: {
                        Image(skeyIcon: "arrow.counterclockwise", size: 16)
                            .foregroundColor(.secondary)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    .help(L10n("shortcut.resetToDefault"))
                    .transition(.opacity)
                }
            }

            // Conflict Warning Badge
            if let conflict = conflictTarget {
                HStack(spacing: 4) {
                    Image(skeyIcon: "exclamationmark.triangle.fill", size: 16)
                        .foregroundColor(.orange)

                    Text(String(format: L10n("shortcut.conflictWarning"), conflict.displayName))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.orange)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.orange.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}
