import AppKit
import SwiftUI

// MARK: - Native NSPopover Preview Controller

@MainActor
public final class ClipboardPreviewPopover: NSObject, NSWindowDelegate {
    private let popover = NSPopover()
    private var hostingController: NSHostingController<FloatingPreviewRootView>?
    private var largePreviewWindow: NSWindow?

    public override init() {
        super.init()
        popover.behavior = .applicationDefined
        popover.animates = false
    }

    public var isShown: Bool {
        popover.isShown
    }

    public var window: NSWindow? {
        popover.contentViewController?.view.window
    }

    public func show(
        viewModel: ClipboardHistoryViewModel,
        relativeTo rect: NSRect,
        of parentView: NSView,
        preferredEdge: NSRectEdge,
        onClose: @escaping () -> Void
    ) {
        guard let window = parentView.window, window.isVisible else {
            close()
            return
        }

        let rootView = FloatingPreviewRootView(viewModel: viewModel, onClose: onClose) { [weak self] item, state in
            self?.openLargePreview(for: item, viewModel: viewModel, state: state, onClose: onClose)
        }
        if let controller = hostingController {
            controller.rootView = rootView
        } else {
            let controller = NSHostingController(rootView: rootView)
            controller.view.frame = NSRect(x: 0, y: 0, width: 440, height: 480)
            popover.contentViewController = controller
            hostingController = controller
        }

        if !popover.isShown {
            popover.show(relativeTo: rect, of: parentView, preferredEdge: preferredEdge)
        } else {
            if popover.contentViewController?.view.window != nil {
                popover.positioningRect = rect
            } else {
                popover.show(relativeTo: rect, of: parentView, preferredEdge: preferredEdge)
            }
        }
    }

    private func openLargePreview(
        for item: ClipboardItem,
        viewModel: ClipboardHistoryViewModel,
        state: ClipboardOCRPreviewState,
        onClose: () -> Void
    ) {
        var initialOCRState = state
        if initialOCRState.mode == .image {
            initialOCRState.mode = .selection
        }
        onClose()

        let window = largePreviewWindow ?? makeLargePreviewWindow()
        let preview = ClipboardPreviewItemView(
            viewModel: viewModel,
            item: item,
            initialOCRState: initialOCRState,
            onOpenLarge: nil
        )
        window.contentView = NSHostingView(rootView: preview.padding(16))
        largePreviewWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeLargePreviewWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 840, height: 660),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n(.previewImage)
        window.contentMinSize = NSSize(width: 520, height: 380)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }

    public func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === largePreviewWindow {
            largePreviewWindow = nil
        }
    }

    public func close() {
        if popover.isShown {
            popover.close()
        }
    }
}

// MARK: - Floating Preview Root View

public struct FloatingPreviewRootView: View {
    @ObservedObject public var viewModel: ClipboardHistoryViewModel
    public let onClose: () -> Void
    private let onOpenLarge: ((ClipboardItem, ClipboardOCRPreviewState) -> Void)?

    public init(viewModel: ClipboardHistoryViewModel, onClose: @escaping () -> Void) {
        self.init(viewModel: viewModel, onClose: onClose, onOpenLarge: nil)
    }

    init(
        viewModel: ClipboardHistoryViewModel,
        onClose: @escaping () -> Void,
        onOpenLarge: ((ClipboardItem, ClipboardOCRPreviewState) -> Void)?
    ) {
        self.viewModel = viewModel
        self.onClose = onClose
        self.onOpenLarge = onOpenLarge
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if viewModel.pasteStackSelected, !viewModel.pasteStackItems.isEmpty {
                PasteStackPreviewView(items: viewModel.pasteStackItems)
            } else if let item = viewModel.activePreviewItem {
                ClipboardPreviewItemView(
                    viewModel: viewModel,
                    item: item,
                    initialOCRState: ClipboardOCRPreviewState(),
                    onOpenLarge: onOpenLarge.map { open in { state in open(item, state) } }
                )
            } else {
                emptyView
            }
        }
        .padding(16)
        .frame(width: 440, height: 480)
        .skeyCard()
    }

    private var emptyView: some View {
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
