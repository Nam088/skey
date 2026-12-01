import AppKit
import Foundation

enum ClipboardStackSelection {
    static func inclusiveRange<T: Equatable>(in items: [T], from anchor: T, to target: T) -> [T]? {
        guard let anchorIndex = items.firstIndex(of: anchor),
              let targetIndex = items.firstIndex(of: target) else { return nil }
        return Array(items[min(anchorIndex, targetIndex)...max(anchorIndex, targetIndex)])
    }
}

// MARK: - Mutations & Item Actions

public extension ClipboardHistoryViewModel {

    func delete(_ item: ClipboardItem) async {
        try? await store.delete(itemID: item.id)
        stackedItemIDs.removeAll { $0 == item.id }
        imageCache.removeObject(forKey: item.id as NSUUID)
        if selectedItemID == item.id {
            selectedItemID = items.first(where: { $0.id != item.id })?.id
        }
        await search(query: searchQuery)
    }

    func clearUnpinned() async {
        try? await store.clearUnpinned()
        stackedItemIDs.removeAll()
        pasteStackSelected = false
        imageCache.removeAllObjects()
        selectedItemID = nil
        await search(query: searchQuery)
    }

    func clearAll() async {
        try? await store.clearAll()
        stackedItemIDs.removeAll()
        pasteStackSelected = false
        imageCache.removeAllObjects()
        selectedItemID = nil
        await search(query: searchQuery)
    }

    func requestClear() {
        if settings.suppressClearAlert {
            Task { await clearUnpinned() }
        } else {
            showClearConfirmation = true
        }
    }

    func requestClearAll() {
        if settings.suppressClearAlert {
            Task { await clearAll() }
        } else {
            showClearAllConfirmation = true
        }
    }

    func togglePin(_ item: ClipboardItem) async {
        try? await store.togglePin(itemID: item.id)
        await search(query: searchQuery)
    }

    func togglePinCurrent() async {
        guard let id = selectedItemID, let item = items.first(where: { $0.id == id }) else { return }
        await togglePin(item)
    }

    func deleteCurrentItem() async {
        if pasteStackSelected {
            removePasteStack()
            return
        }
        guard let id = selectedItemID else { return }
        let idsToDelete = stackedItemIDs.contains(id) ? stackedItemIDs : [id]
        for deleteID in idsToDelete {
            try? await store.delete(itemID: deleteID)
            imageCache.removeObject(forKey: deleteID as NSUUID)
        }
        stackedItemIDs.removeAll()
        if idsToDelete.contains(id) {
            selectedItemID = nil
        }
        await search(query: searchQuery)
    }

    // MARK: - Multi-selection / Paste Stack

    func toggleStack(_ item: ClipboardItem) {
        pasteStackSelected = false
        if let index = stackedItemIDs.firstIndex(of: item.id) {
            stackedItemIDs.remove(at: index)
            if stackAnchorID == item.id {
                stackAnchorID = stackedItemIDs.first
            }
        } else {
            if stackedItemIDs.isEmpty {
                stackAnchorID = item.id
            }
            stackedItemIDs.append(item.id)
        }
    }

    func selectStackRange(to item: ClipboardItem) {
        pasteStackSelected = false
        let ordered = displayOrder
        guard ordered.contains(where: { $0.id == item.id }) else {
            toggleStack(item)
            return
        }
        let anchorID = stackAnchorID ?? stackedItemIDs.first ?? selectedItemID ?? item.id
        guard let rangeIDs = ClipboardStackSelection.inclusiveRange(
            in: ordered.map(\.id),
            from: anchorID,
            to: item.id
        ) else {
            toggleStack(item)
            return
        }
        stackAnchorID = anchorID
        let selectedIDs = Set(stackedItemIDs).union(rangeIDs)
        stackedItemIDs = ordered.map(\.id).filter { selectedIDs.contains($0) }
    }

    func stackPosition(of item: ClipboardItem) -> Int? {
        guard let index = stackedItemIDs.firstIndex(of: item.id) else { return nil }
        return index + 1
    }

    func selectPasteStack() {
        pasteStackSelected = true
    }

    func removePasteStack() {
        stackedItemIDs.removeAll()
        stackAnchorID = nil
        pasteStackSelected = false
    }

    func openPreferences() {
        onCloseForAction?()
        NSApp.activate(ignoringOtherApps: true)
        openPreferencesHandler?()
    }

    // MARK: - Search Field Editing Chords

    func clearSearchField() {
        searchQuery = ""
    }

    func deleteCharFromSearch() {
        guard !searchQuery.isEmpty else { return }
        searchQuery.removeLast()
    }

    func deleteWordFromSearch() {
        let remaining = searchQuery.split(separator: " ").dropLast().joined(separator: " ")
        searchQuery = remaining.isEmpty ? "" : "\(remaining) "
    }
}
