import AppKit
import SwiftUI

// MARK: - Footer (Views/FooterView.swift Parity)

public struct ClipboardFooterView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject public var viewModel: ClipboardHistoryViewModel
    public let onClose: () -> Void

    @State private var showClear = true
    @State private var showClearAll = false

    public init(viewModel: ClipboardHistoryViewModel, onClose: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: 0) {
            Divider().opacity(0.75)
                .padding(.horizontal, ClipboardPopupUI.horizontalSeparatorPadding)
                .padding(.bottom, ClipboardPopupUI.verticalSeparatorPadding)

            ZStack {
                ClipboardFooterActionRow(
                    title: L10n(.clearClipboard),
                    icon: "trash",
                    shortcut: "⌘⌥⌫"
                ) {
                    withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.15)) {
                        viewModel.requestClear()
                    }
                }
                .invisible(!showClear)

                ClipboardFooterActionRow(
                    title: L10n(.clearAllClipboard),
                    icon: "trash",
                    shortcut: "⌘⌥⇧⌫"
                ) {
                    withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.15)) {
                        viewModel.requestClearAll()
                    }
                }
                .invisible(!showClearAll)
            }
            .onChange(of: viewModel.currentModifierFlags) { _, _ in
                showClear = !viewModel.clearAllModifiersPressed
                showClearAll = viewModel.clearAllModifiersPressed
            }

            ClipboardFooterActionRow(title: L10n(.clipboardSettings), icon: "gearshape.fill", shortcut: "⌘,") {
                viewModel.openPreferences()
            }

            ClipboardFooterActionRow(title: L10n(.clipboardAbout), icon: "info.circle.fill") {
                showAbout()
            }

            ClipboardFooterActionRow(title: L10n(.clipboardQuit), icon: "xmark.circle.fill", shortcut: "⌘Q") {
                onClose()
                NSApp.terminate(nil)
            }
        }
        .padding(.horizontal, ClipboardPopupUI.horizontalPadding)
        .padding(.bottom, ClipboardPopupUI.verticalPadding)
        .onHover { hovering in
            if hovering {
                viewModel.clearHoverSelection()
            }
        }
    }

    private func showAbout() {
        onClose()
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "SKey"
        alert.informativeText = "Bộ gõ tiếng Việt siêu nhẹ & Clipboard Manager thông minh cho macOS.\nPhiên bản 1.0.0"
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

// MARK: - Footer Action Row

public struct ClipboardFooterActionRow: View {
    public let title: String
    public let icon: String?
    public let shortcut: String?
    public let action: () -> Void
    @State private var isHovered = false

    public init(title: String, icon: String? = nil, shortcut: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.shortcut = shortcut
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon {
                    Image(skeyIcon: icon, size: 16)
                        .foregroundStyle(isHovered ? SKeyTheme.accent : Color.secondary)
                }
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.primary)
                Spacer()
                if let shortcut {
                    KeyCapBadge(shortcut, isHighlighted: isHovered)
                }
            }
            .frame(minHeight: ClipboardPopupUI.itemHeight)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: ClipboardPopupUI.cornerRadius, style: .continuous)
                    .fill(isHovered ? SKeyTheme.accent.opacity(0.14) : Color.white.opacity(0.001))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
