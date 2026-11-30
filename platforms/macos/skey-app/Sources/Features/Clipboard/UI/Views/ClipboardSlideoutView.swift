import AppKit
import SwiftUI

// MARK: - Slideout Content (Toolbar + Content Preview)

public struct SlideoutContentView: View {
    @ObservedObject public var viewModel: ClipboardHistoryViewModel
    public let onClose: () -> Void

    public init(viewModel: ClipboardHistoryViewModel, onClose: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: 8) {
            ClipboardToolbarView(viewModel: viewModel)

            if viewModel.pasteStackSelected, !viewModel.pasteStackItems.isEmpty {
                PasteStackPreviewView(items: viewModel.pasteStackItems)
            } else if let item = viewModel.activePreviewItem {
                ClipboardPreviewItemView(viewModel: viewModel, item: item)
            } else {
                emptyPreview
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .padding(.top, 8)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var emptyPreview: some View {
        VStack(spacing: 8) {
            Spacer()
            SKeyIconBadge("sidebar.right", color: SKeyTheme.accent, size: 40, iconSize: 22)
            Text(L10n(.previewEmpty))
                .font(.system(size: 12))
                .foregroundStyle(Color(nsColor: .secondaryLabelColor))
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Toolbar View

public struct ClipboardToolbarView: View {
    @ObservedObject public var viewModel: ClipboardHistoryViewModel

    public init(viewModel: ClipboardHistoryViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        HStack(alignment: .center) {
            HStack(spacing: 8) {
                SKeyIconBadge(headerIcon, color: SKeyTheme.accent)
                Text(headerTitle)
                    .font(.system(size: 13, weight: .semibold))
            }

            Spacer()

            if viewModel.pasteStackSelected {
                ToolbarIconButton(
                    icon: "stop",
                    helpText: L10n(.clipboardPasteStackRemove),
                    isDestructive: true
                ) {
                    viewModel.removePasteStack()
                }
            } else if let item = viewModel.activePreviewItem {
                HStack(spacing: 4) {
                    ToolbarIconButton(
                        icon: item.isPinned ? "pin.slash.fill" : "pin",
                        helpText: item.isPinned ? L10n(.clipboardUnpin) : L10n(.clipboardPin),
                        isActive: item.isPinned
                    ) {
                        Task { await viewModel.togglePin(item) }
                    }

                    ToolbarIconButton(
                        icon: "trash",
                        helpText: L10n(.clipboardDelete),
                        isDestructive: true
                    ) {
                        Task { await viewModel.delete(item) }
                    }
                }
            }
        }
        .frame(minHeight: 30)
    }

    private var headerTitle: String {
        if viewModel.pasteStackSelected {
            return L10n(.clipboardPasteStackTitle)
        }
        guard let item = viewModel.activePreviewItem else { return L10n(.previewTitle) }
        return item.contentType == .image ? L10n(.previewImage) : L10n(.previewText)
    }

    private var headerIcon: String {
        if viewModel.pasteStackSelected {
            return "square.stack.3d.up"
        }
        guard let item = viewModel.activePreviewItem else { return "eye" }
        return item.contentType == .image ? "photo" : "doc.text"
    }
}

// MARK: - Toolbar Icon Button Component

private struct ToolbarIconButton: View {
    let icon: String
    let helpText: String
    var isActive: Bool = false
    var isDestructive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(skeyIcon: icon, size: 16)
                .foregroundStyle(isActive ? SKeyTheme.accent : isDestructive ? Color.red.opacity(0.85) : Color.primary)
        }
        .buttonStyle(SKeyButtonStyle(isDestructive ? .destructive : .secondary, isSquare: true))
        .help(helpText)
        .accessibilityLabel(helpText)
    }
}
