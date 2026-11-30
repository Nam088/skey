import AppKit
import SwiftUI

// MARK: - Clipboard History Popup Main Content View

public struct ClipboardHistoryContentView: View {
    @ObservedObject public var viewModel: ClipboardHistoryViewModel
    public let onClose: () -> Void
    @FocusState private var searchFieldFocused: Bool

    public init(viewModel: ClipboardHistoryViewModel, onClose: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onClose = onClose
    }

    public var body: some View {
        ZStack {
            popupBackground

            VStack(spacing: 0) {
                header
                historySection
                if viewModel.settings.showFooter {
                    ClipboardFooterView(viewModel: viewModel, onClose: onClose)
                }
            }
            .frame(width: ClipboardPopupUI.menuWidth)

            if viewModel.showClearConfirmation {
                ClipboardClearConfirmationView(viewModel: viewModel, isClearAll: false)
            } else if viewModel.showClearAllConfirmation {
                ClipboardClearConfirmationView(viewModel: viewModel, isClearAll: true)
            }
        }
        .frame(
            width: ClipboardPopupUI.menuWidth,
            height: viewModel.desiredHeight
        )
        .coordinateSpace(name: "clipboardPopupCoordinates")
        .onPreferenceChange(SelectedRowFramePreferenceKey.self) { rect in
            guard let rect, viewModel.selectedRowSwiftUIFrame != rect else { return }
            DispatchQueue.main.async {
                viewModel.selectedRowSwiftUIFrame = rect
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onAppear {
            viewModel.onCloseForAction = onClose
            viewModel.resetPresentationState()
            // Delay focus to avoid competing with window entrance animation
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                searchFieldFocused = true
            }
        }
    }

    private var popupBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        return ZStack {
            Color.clear
                .skeyGlassSurface(in: shape)
                .allowsHitTesting(false)

            if #available(macOS 15.0, *) {
                Color.clear
                    .contentShape(shape)
                    .gesture(WindowDragGesture())
            } else {
                ClipboardWindowDragBackground()
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Header

    private var header: some View {
        SearchFieldView(query: $viewModel.searchQuery) {
            viewModel.confirmSelection()
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    // MARK: - History Section

    private var historySection: some View {
        VStack(spacing: 0) {
            if !viewModel.stackedItemIDs.isEmpty {
                PasteStackCollapsedView(
                    stackItems: viewModel.pasteStackItems,
                    totalCount: viewModel.stackedItemIDs.count,
                    isSelected: viewModel.pasteStackSelected,
                    onSelect: { viewModel.selectPasteStack() },
                    onCancel: { viewModel.removePasteStack() }
                )
                .padding(.horizontal, ClipboardPopupUI.horizontalSeparatorPadding)
                .padding(.top, ClipboardPopupUI.verticalSeparatorPadding)

                Divider().opacity(0.75)
                    .padding(.horizontal, ClipboardPopupUI.horizontalSeparatorPadding)
                    .padding(.vertical, ClipboardPopupUI.verticalSeparatorPadding)
            }

            if viewModel.settings.pinTo == .top {
                pinsSection(showsBottomSeparator: true)
            }

            listBody

            if viewModel.settings.pinTo == .bottom {
                pinsSection(showsBottomSeparator: false)
            }
        }
        .onHover { hovering in
            if !hovering {
                viewModel.clearHoverSelection()
            }
        }
    }

    @ViewBuilder
    private func pinsSection(showsBottomSeparator: Bool) -> some View {
        if !viewModel.pinnedItems.isEmpty {
            Divider().opacity(0.75)
                .padding(.horizontal, ClipboardPopupUI.horizontalSeparatorPadding)
                .padding(.vertical, ClipboardPopupUI.verticalSeparatorPadding)

            pinRows

            if showsBottomSeparator && !viewModel.unpinnedItems.isEmpty {
                Divider().opacity(0.75)
                    .padding(.horizontal, ClipboardPopupUI.horizontalSeparatorPadding)
                    .padding(.vertical, 4)
            }
        }
    }

    @ViewBuilder
    private var listBody: some View {
        if viewModel.items.isEmpty {
            emptyState
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        historyRows
                    }
                    .padding(.horizontal, ClipboardPopupUI.horizontalPadding)
                    .padding(.top, ClipboardPopupUI.verticalSeparatorPadding)
                    .padding(.bottom, ClipboardPopupUI.verticalSeparatorPadding)
                }
                .onAppear {
                    // Re-anchor the list at the beginning whenever the popup
                    // is presented, instead of retaining the previous scroll
                    // offset from the last presentation.
                    // Pinned rows are rendered outside this ScrollView. Scrolling
                    // to a pinned id is a no-op and leaves a reused popup at its
                    // previous offset, so anchor to the first scrollable row.
                    if let firstID = viewModel.unpinnedItems.first?.id {
                        DispatchQueue.main.async {
                            proxy.scrollTo(firstID, anchor: .top)
                        }
                    }
                }
                .onChange(of: viewModel.scrollTargetID) { _, targetID in
                    if let targetID, viewModel.unpinnedItems.contains(where: { $0.id == targetID }) {
                        let anchor: UnitPoint = targetID == viewModel.unpinnedItems.first?.id ? .top : .center
                        proxy.scrollTo(targetID, anchor: anchor)
                    }
                }
                .onChange(of: viewModel.scrollResetToken) { _, _ in
                    if let firstID = viewModel.unpinnedItems.first?.id {
                        proxy.scrollTo(firstID, anchor: .top)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Spacer()
            SKeyIconBadge(
                viewModel.searchQuery.isEmpty ? "doc.on.clipboard" : "magnifyingglass",
                color: SKeyTheme.accent,
                size: 40,
                iconSize: 22
            )
            Text(viewModel.searchQuery.isEmpty ? L10n(.clipboardEmpty) : L10n(.clipboardNoMatches))
                .font(.system(size: 12))
                .foregroundStyle(Color(nsColor: .secondaryLabelColor))
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 70)
        .padding(.vertical, 8)
    }

    private var historyRows: some View {
        let ordered = viewModel.displayOrder
        let indexMap = viewModel.indexMap
        // Build this once per view update. Calling `contains` on the array for
        // every row made stack connection checks O(rows × stackSize).
        let stackedIDs = Set(viewModel.stackedItemIDs)
        return ForEach(viewModel.unpinnedItems) { item in
            row(for: item, in: ordered, indexMap: indexMap, stackedIDs: stackedIDs)
        }
    }

    private func row(for item: ClipboardItem, in ordered: [ClipboardItem], indexMap: [UUID: Int], stackedIDs: Set<UUID>) -> some View {
        let index = indexMap[item.id] ?? 0
        let isSelected = viewModel.selectedItemID == item.id
        let previousSelected = index > 0 && stackedIDs.contains(ordered[index - 1].id)
        let nextSelected = index < ordered.count - 1 && stackedIDs.contains(ordered[index + 1].id)
        let selectionAppearance: SelectionAppearance = {
            switch (previousSelected, nextSelected) {
            case (true, false): return .topConnection
            case (false, true): return .bottomConnection
            case (true, true): return .topBottomConnection
            default: return .none
            }
        }()
        let thumbnail = item.contentType == .image ? viewModel.cachedThumbnail(for: item) : nil

        return ClipboardListItemView(
            item: item,
            index: index,
            isSelected: isSelected,
            selectionAppearance: selectionAppearance,
            attributedTitle: viewModel.attributedTitle(for: item),
            appIcon: viewModel.appIcon(for: item.sourceBundleID),
            thumbnail: thumbnail,
            colorSwatchImage: thumbnail == nil ? viewModel.colorSwatch(for: item) : nil,
            stackPosition: viewModel.stackPosition(of: item),
            showApplicationIcons: viewModel.settings.showApplicationIcons,
            imageThumbnailHeight: CGFloat(viewModel.settings.imageThumbnailHeight),
            onHoverSelect: { id, hovering in viewModel.selectOnHover(id: id, hovering: hovering) },
            onToggleStack: { viewModel.toggleStack(item) },
            onTogglePin: { Task { await viewModel.togglePin(item) } },
            onDelete: { Task { await viewModel.delete(item) } },
            onTap: {
                let flags = NSEvent.modifierFlags.union(viewModel.currentModifierFlags)
                if flags.contains(.command) {
                    viewModel.toggleStack(item)
                } else if flags.contains(.shift) {
                    viewModel.selectStackRange(to: item)
                } else {
                    viewModel.selectRow(item)
                }
            },
            thumbnailLoader: { await viewModel.fullImage(for: item) }
        )
        .equatable()
        .contextMenu {
            Button {
                viewModel.selectRow(item, asPlainText: false)
            } label: {
                SKeyIconLabel(L10n(.clipboardPaste), icon: "doc.on.clipboard")
            }

            if item.contentType == .richText || item.contentType == .plainText {
                Button {
                    viewModel.selectRow(item, asPlainText: true)
                } label: {
                    SKeyIconLabel(L10n(.clipboardPasteAsPlainText), icon: "text.alignleft")
                }
            }

            Divider().opacity(0.75)

            Button {
                Task { await viewModel.togglePin(item) }
            } label: {
                SKeyIconLabel(
                    item.isPinned ? L10n(.clipboardUnpin) : L10n(.clipboardPin),
                    icon: item.isPinned ? "pin.slash" : "pin"
                )
            }

            Divider().opacity(0.75)

            Button(role: .destructive) {
                Task { await viewModel.delete(item) }
            } label: {
                SKeyIconLabel(L10n(.clipboardDelete), icon: "trash")
            }
        }
        .background {
            if isSelected {
                GeometryReader { geo in
                    Color.clear.preference(
                        key: SelectedRowFramePreferenceKey.self,
                        value: geo.frame(in: .named("clipboardPopupCoordinates"))
                    )
                }
            }
        }
        .id(item.id)
    }

    @ViewBuilder
    private var pinRows: some View {
        let ordered = viewModel.displayOrder
        let indexMap = viewModel.indexMap
        let stackedIDs = Set(viewModel.stackedItemIDs)
        LazyVStack(spacing: 0) {
            ForEach(viewModel.pinnedItems) { item in
                row(for: item, in: ordered, indexMap: indexMap, stackedIDs: stackedIDs)
            }
        }
        .padding(.horizontal, ClipboardPopupUI.horizontalPadding)
    }
}

private struct ClipboardWindowDragBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> DragView {
        DragView()
    }

    func updateNSView(_ view: DragView, context: Context) {}

    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}

// MARK: - Preference Key

private struct SelectedRowFramePreferenceKey: PreferenceKey {
    static var defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue() {
            value = next
        }
    }
}
