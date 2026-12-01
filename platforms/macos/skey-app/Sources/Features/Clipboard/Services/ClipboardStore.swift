import AppKit
import Foundation

// MARK: - ClipboardStore Actor

public actor ClipboardStore {
    private let policy: ClipboardRetentionPolicy
    private let repository: ClipboardRepository
    private let payloadStore: PayloadStoring
    private let sortOrderProvider: @Sendable () -> ClipboardSortOrder
    private let pinPlacementProvider: @Sendable () -> ClipboardPinTo
    private let pinnedOrderProvider: @Sendable () -> [String]
    private let searchModeProvider: @Sendable () -> String
    private let autoExpireOTPProvider: @Sendable () -> Bool
    private let onClearSystemPasteboard: @Sendable () -> Void

    public nonisolated let events: AsyncStream<ClipboardEvent>
    private let eventContinuation: AsyncStream<ClipboardEvent>.Continuation

    private var isPaused = false
    private var ignoreNextCount = 0
    private var cachedItems: [ClipboardItem] = []
    private var isCacheLoaded = false

    public init(
        policy: ClipboardRetentionPolicy = ClipboardRetentionPolicy(
            exclusionRulesProvider: {
                ClipboardRetentionPolicy.defaultExclusionRules
                    + AppSettings.shared.clipboard.excludedAppBundleIDs.map { ExclusionRule(bundleID: $0) }
            },
            ignoredTextPatternsProvider: {
                AppSettings.shared.clipboard.ignoredTextPatterns
            },
            historyLimitProvider: { AppSettings.shared.clipboard.historyLimit }
        ),
        repository: ClipboardRepository? = nil,
        payloadStore: PayloadStoring = FileSystemPayloadStore(),
        sortOrderProvider: @escaping @Sendable () -> ClipboardSortOrder = { AppSettings.shared.clipboard.sortOrder },
        pinPlacementProvider: @escaping @Sendable () -> ClipboardPinTo = { AppSettings.shared.clipboard.pinTo },
        pinnedOrderProvider: @escaping @Sendable () -> [String] = { AppSettings.shared.clipboard.pinnedItemOrder },
        searchModeProvider: @escaping @Sendable () -> String = { AppSettings.shared.clipboard.searchMode },
        autoExpireOTPProvider: @escaping @Sendable () -> Bool = { AppSettings.shared.clipboard.autoExpireOTP },
        onClearSystemPasteboard: @escaping @Sendable () -> Void = {
            Task { @MainActor in NSPasteboard.general.clearContents() }
        }
    ) {
        let repo: ClipboardRepository
        if let injected = repository {
            repo = injected
        } else {
            repo = (try? SQLiteClipboardRepository()) ?? InMemoryClipboardRepository()
        }
        self.policy = policy
        self.repository = repo
        self.payloadStore = payloadStore
        self.sortOrderProvider = sortOrderProvider
        self.pinPlacementProvider = pinPlacementProvider
        self.pinnedOrderProvider = pinnedOrderProvider
        self.searchModeProvider = searchModeProvider
        self.autoExpireOTPProvider = autoExpireOTPProvider
        self.onClearSystemPasteboard = onClearSystemPasteboard

        let (stream, continuation) = AsyncStream.makeStream(of: ClipboardEvent.self)
        self.events = stream
        self.eventContinuation = continuation

        Task(priority: .userInitiated) { [repo] in
            try? await repo.backfillNormalizedSearchText()
            let items = (try? await repo.fetchAllForPolicyEvaluation()) ?? []
            await self.setInitialCache(items)
        }
    }

    private func setInitialCache(_ items: [ClipboardItem]) {
        self.cachedItems = Self.applyPinOrder(
            Self.applySortOrder(sortOrderProvider(), to: items),
            pinTo: pinPlacementProvider(),
            pinnedOrder: pinnedOrderProvider()
        )
        self.isCacheLoaded = true
    }

    public func getCachedItems() -> [ClipboardItem] {
        return cachedItems
    }

    public func setPaused(_ paused: Bool) {
        self.isPaused = paused
    }

    public func togglePaused() -> Bool {
        self.isPaused.toggle()
        return self.isPaused
    }

    public func getIsPaused() -> Bool {
        self.isPaused
    }

    public func ignoreNextCopy() {
        ignoreNextCount += 1
    }

    public func capture(_ candidate: CapturedClipboardContent) async throws {
        guard !isPaused else { return }
        if ignoreNextCount > 0 {
            ignoreNextCount -= 1
            return
        }
        let existing = isCacheLoaded ? cachedItems : try await repository.fetchAllForPolicyEvaluation()
        let decision = policy.decide(candidate, existing: existing)

        switch decision {
        case .skip:
            return

        case .bumpExisting(let itemID):
            try await repository.bumpToTop(itemID: itemID)
            if let idx = cachedItems.firstIndex(where: { $0.id == itemID }) {
                var item = cachedItems.remove(at: idx)
                item.capturedAt = Date()
                item.copyCount += 1
                cachedItems.insert(item, at: 0)
                // Bumping changes visible metadata (timestamp/count), so observers
                // must receive an update even though no new row was inserted.
                eventContinuation.yield(.updated(item))
            }

        case .retainFull, .retainMetadataOnly:
            var payloadPath: String?
            var hasFullPayload = false
            var payloadSizeBytes = candidate.payloadSizeBytes
            if decision == .retainFull {
                if let data = candidate.payloadData {
                    if let path = try? payloadStore.write(data) {
                        payloadPath = path
                        hasFullPayload = true
                        // The captured byte count can be absent for pasteboard
                        // providers; persist the authoritative payload size.
                        payloadSizeBytes = data.count
                    }
                }
            }

            let item = ClipboardItem(
                contentType: candidate.contentType,
                contentHash: candidate.contentHash,
                textContent: candidate.textContent,
                payloadPath: payloadPath,
                payloadSizeBytes: payloadSizeBytes,
                hasFullPayload: hasFullPayload,
                previewText: Self.derivePreview(candidate),
                sourceBundleID: candidate.sourceBundleID,
                capturedAt: Date()
            )
            try await repository.insert(item)
            cachedItems.insert(item, at: 0)
            eventContinuation.yield(.added(item))

            if item.contentType == .image, item.hasFullPayload, let imageData = candidate.payloadData {
                let itemID = item.id
                Task.detached(priority: .utility) { [weak self] in
                    guard let ocrText = try? ClipboardOCRService.recognizeText(from: imageData) else { return }
                    await self?.indexRecognizedText(ocrText, for: itemID)
                }
            }

            if autoExpireOTPProvider(), Self.isSensitiveOTP(candidate.textContent) {
                Task { [weak self, itemID = item.id] in
                    try? await Task.sleep(nanoseconds: 60 * 1_000_000_000)
                    try? await self?.delete(itemID: itemID)
                }
            }

            try await pruneIfNeeded(knownExisting: existing + [item])
        }
    }

    public static func isSensitiveOTP(_ text: String?) -> Bool {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return false }
        let isDigits = text.allSatisfy({ $0.isNumber })
        return isDigits && (text.count == 6 || text.count == 4 || text.count == 8)
    }

    public func fetchHistory(matching query: String) async throws -> [ClipboardItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && isCacheLoaded {
            let ordered = Self.applySortOrder(sortOrderProvider(), to: cachedItems)
            return Self.applyPinOrder(ordered, pinTo: pinPlacementProvider(), pinnedOrder: pinnedOrderProvider())
        }

        let normalizedQuery = ClipboardItem.vietnameseFold(trimmed)
        let isFuzzy = searchModeProvider().caseInsensitiveCompare("Exact") != .orderedSame

        if !trimmed.isEmpty && isCacheLoaded {
            let ranked = SearchRanking().rank(
                cachedItems,
                matchingNormalized: normalizedQuery,
                original: query,
                fuzzy: isFuzzy
            )
            return Self.applyPinOrder(ranked, pinTo: pinPlacementProvider(), pinnedOrder: pinnedOrderProvider())
        }

        let candidates = try await repository.fetchAll(matching: isFuzzy ? "" : normalizedQuery)
        if trimmed.isEmpty && !isCacheLoaded {
            setInitialCache(candidates)
        }
        let ranked = SearchRanking().rank(candidates, matchingNormalized: normalizedQuery, original: query, fuzzy: isFuzzy)

        let ordered = trimmed.isEmpty
            ? Self.applySortOrder(sortOrderProvider(), to: ranked)
            : ranked

        return Self.applyPinOrder(ordered, pinTo: pinPlacementProvider(), pinnedOrder: pinnedOrderProvider())
    }

    private static func applySortOrder(_ order: ClipboardSortOrder, to items: [ClipboardItem]) -> [ClipboardItem] {
        switch order {
        case .lastCopiedAt:
            return items
        case .firstCopiedAt:
            return items.sorted {
                if $0.firstCopiedAt != $1.firstCopiedAt { return $0.firstCopiedAt > $1.firstCopiedAt }
                return $0.capturedAt > $1.capturedAt
            }
        case .numberOfCopies:
            return items.sorted {
                if $0.copyCount != $1.copyCount { return $0.copyCount > $1.copyCount }
                return $0.capturedAt > $1.capturedAt
            }
        }
    }

    /// Applies pin placement while preserving the order produced by the selected sort.
    /// Kept pure so ordering regressions can be tested without an actor or AppKit.
    public static func applyPinOrder(_ items: [ClipboardItem], pinTo: ClipboardPinTo, pinnedOrder: [String] = []) -> [ClipboardItem] {
        let rawPinned = items.filter(\.isPinned)
        let pinned: [ClipboardItem]
        if pinnedOrder.isEmpty {
            pinned = rawPinned
        } else {
            let orderIndex = Dictionary(uniqueKeysWithValues: pinnedOrder.enumerated().map { ($0.element, $0.offset) })
            pinned = rawPinned.sorted { lhs, rhs in
                let lIdx = orderIndex[lhs.id.uuidString] ?? Int.max
                let rIdx = orderIndex[rhs.id.uuidString] ?? Int.max
                if lIdx != rIdx { return lIdx < rIdx }
                return lhs.capturedAt > rhs.capturedAt
            }
        }
        let unpinned = items.filter { !$0.isPinned }
        return pinTo == .bottom ? unpinned + pinned : pinned + unpinned
    }

    public func updateTextContent(itemID: UUID, newText: String) async throws {
        let preview = Self.deriveTextPreview(from: newText)
        let normalized = ClipboardItem.vietnameseFold("\(newText) \(preview)")
        try await repository.updateTextContent(
            itemID: itemID,
            textContent: newText,
            previewText: preview,
            normalizedSearchText: normalized
        )
        if let idx = cachedItems.firstIndex(where: { $0.id == itemID }) {
            cachedItems[idx].textContent = newText
            cachedItems[idx].previewText = preview
            cachedItems[idx].normalizedSearchText = normalized
            eventContinuation.yield(.updated(cachedItems[idx]))
        }
    }

    public func reorderPinned(ids: [UUID]) async {
        let order = ids.map(\.uuidString)
        await MainActor.run {
            AppSettings.shared.clipboard.pinnedItemOrder = order
        }
    }

    public func togglePin(itemID: UUID) async throws {
        let existing = isCacheLoaded ? cachedItems : try await repository.fetchAllForPolicyEvaluation()
        guard let item = existing.first(where: { $0.id == itemID }) else { return }
        let newValue = !item.isPinned
        try await repository.setPinned(itemID: itemID, isPinned: newValue)
        if let idx = cachedItems.firstIndex(where: { $0.id == itemID }) {
            cachedItems[idx].isPinned = newValue
        }
        var updated = item
        updated.isPinned = newValue
        eventContinuation.yield(.updated(updated))
    }

    public func loadPayloadData(for item: ClipboardItem) async -> Data? {
        guard item.hasFullPayload, let path = item.payloadPath else { return nil }
        return try? payloadStore.read(at: path)
    }

    public func delete(itemID: UUID) async throws {
        let existing = isCacheLoaded ? cachedItems : try await repository.fetchAllForPolicyEvaluation()
        if let item = existing.first(where: { $0.id == itemID }) {
            payloadStore.delete(at: item.payloadPath)
        }
        try await repository.delete(itemID: itemID)
        cachedItems.removeAll(where: { $0.id == itemID })
        eventContinuation.yield(.removed(itemID: itemID))
    }

    public func clearAll(clearSystemPasteboard: Bool = true) async throws {
        let items = isCacheLoaded ? cachedItems : try await repository.fetchAllForPolicyEvaluation()
        for item in items {
            payloadStore.delete(at: item.payloadPath)
        }
        try await repository.deleteAll()
        cachedItems.removeAll()
        eventContinuation.yield(.clearedAll)
        if clearSystemPasteboard {
            onClearSystemPasteboard()
        }
    }

    public func clearUnpinned() async throws {
        let items = isCacheLoaded ? cachedItems : try await repository.fetchAllForPolicyEvaluation()
        for item in items where !item.isPinned {
            payloadStore.delete(at: item.payloadPath)
            try await repository.delete(itemID: item.id)
            eventContinuation.yield(.removed(itemID: item.id))
        }
        cachedItems.removeAll(where: { !$0.isPinned })
    }

    private func pruneIfNeeded(knownExisting: [ClipboardItem]) async throws {
        let toPrune = policy.itemsToPrune(existing: knownExisting)
        guard !toPrune.isEmpty else { return }

        let pruneSet = Set(toPrune)
        let byID = Dictionary(knownExisting.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for id in toPrune {
            if let item = byID[id] {
                payloadStore.delete(at: item.payloadPath)
            }
            try await repository.delete(itemID: id)
            eventContinuation.yield(.removed(itemID: id))
        }
        cachedItems.removeAll(where: { pruneSet.contains($0.id) })
    }

    private func indexRecognizedText(_ text: String, for itemID: UUID) async {
        let folded = ClipboardItem.vietnameseFold(text.components(separatedBy: .newlines).joined(separator: " "))
        guard !folded.isEmpty,
              let item = cachedItems.first(where: { $0.id == itemID && $0.hasFullPayload }) else { return }

        let normalized = [item.normalizedSearchText, folded].filter { !$0.isEmpty }.joined(separator: " ")
        do {
            try await repository.updateNormalizedSearchText(itemID: itemID, normalizedSearchText: normalized)
        } catch {
            return
        }
        guard let index = cachedItems.firstIndex(where: { $0.id == itemID }) else { return }
        cachedItems[index].normalizedSearchText = normalized
        eventContinuation.yield(.updated(cachedItems[index]))
    }

    public static func formatInvisibleCharacters(_ text: String) -> String {
        var result = text
            .replacingOccurrences(of: "\r\n", with: "⏎")
            .replacingOccurrences(of: "\n", with: "⏎")
            .replacingOccurrences(of: "\t", with: "⇥")

        let leadingCount = result.prefix(while: { $0 == " " }).count
        let trailingCount = leadingCount == result.count ? 0 : result.reversed().prefix(while: { $0 == " " }).count
        if leadingCount > 0 || trailingCount > 0 {
            let start = result.index(result.startIndex, offsetBy: leadingCount)
            let end = result.index(result.endIndex, offsetBy: -trailingCount)
            let middle = result[start..<end]
            result = String(repeating: "·", count: leadingCount) + middle + String(repeating: "·", count: trailingCount)
        }
        return result
    }

    public static func calculateDiskUsageBytes() -> Int64 {
        let fm = FileManager.default
        guard let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return 0
        }
        let baseDir = appSupport.appendingPathComponent("com.nam088.skey")
        var total: Int64 = 0

        for name in ["clipboard.sqlite3", "clipboard.sqlite3-wal", "clipboard.sqlite3-shm"] {
            let fileURL = baseDir.appendingPathComponent(name)
            if let size = (try? fm.attributesOfItem(atPath: fileURL.path)[.size] as? NSNumber)?.int64Value {
                total += size
            }
        }

        let payloadsDir = baseDir.appendingPathComponent("ClipboardPayloads")
        if let enumerator = fm.enumerator(at: payloadsDir, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) {
            for case let fileURL as URL in enumerator {
                if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                   values.isRegularFile == true,
                   let size = values.fileSize {
                    total += Int64(size)
                }
            }
        }
        return total
    }

    private static func deriveTextPreview(from raw: String) -> String {
        let lines = raw.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let preview = lines.joined(separator: " ")
        return String(preview.prefix(200))
    }

    private static func derivePreview(_ candidate: CapturedClipboardContent) -> String {
        switch candidate.contentType {
        case .plainText, .richText:
            return deriveTextPreview(from: candidate.textContent ?? "")
        case .image:
            let size = ByteCountFormatter.string(fromByteCount: Int64(candidate.payloadSizeBytes), countStyle: .file)
            return "Image (\(size))"
        case .fileReference:
            guard let path = candidate.textContent, !path.isEmpty else { return "File" }
            return URL(fileURLWithPath: path).lastPathComponent
        }
    }
}

// MARK: - InMemory Fallback Repository

actor InMemoryClipboardRepository: ClipboardRepository {
    private var items: [ClipboardItem] = []

    init() {}

    func insert(_ item: ClipboardItem) async throws {
        items.removeAll(where: { $0.id == item.id })
        items.insert(item, at: 0)
    }

    func fetchAll(matching query: String) async throws -> [ClipboardItem] {
        if query.isEmpty { return items }
        return items.filter { $0.normalizedSearchText.contains(query) }
    }

    func fetchAllForPolicyEvaluation() async throws -> [ClipboardItem] {
        items
    }

    func bumpToTop(itemID: UUID) async throws {
        if let idx = items.firstIndex(where: { $0.id == itemID }) {
            var item = items.remove(at: idx)
            item.capturedAt = Date()
            item.copyCount += 1
            items.insert(item, at: 0)
        }
    }

    func setPinned(itemID: UUID, isPinned: Bool) async throws {
        if let idx = items.firstIndex(where: { $0.id == itemID }) {
            items[idx].isPinned = isPinned
        }
    }

    func updateTextContent(itemID: UUID, textContent: String, previewText: String, normalizedSearchText: String) async throws {
        if let idx = items.firstIndex(where: { $0.id == itemID }) {
            items[idx].textContent = textContent
            items[idx].previewText = previewText
            items[idx].normalizedSearchText = normalizedSearchText
        }
    }

    func updateNormalizedSearchText(itemID: UUID, normalizedSearchText: String) async throws {
        if let index = items.firstIndex(where: { $0.id == itemID }) {
            items[index].normalizedSearchText = normalizedSearchText
        }
    }

    func delete(itemID: UUID) async throws {
        items.removeAll(where: { $0.id == itemID })
    }

    func deleteAll() async throws {
        items.removeAll()
    }

    func backfillNormalizedSearchText() async throws {}
}
