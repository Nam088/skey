import AppKit
import SwiftUI

// MARK: - ClipboardSettingsTab

public struct ClipboardSettingsTab: View {
    @ObservedObject var clipboardSettings = AppSettings.shared.clipboard
    @ObservedObject var shortcutSettings = AppSettings.shared.shortcuts
    @ObservedObject var loc = LocalizationService.shared
    @ObservedObject var navState = SettingsNavigationState.shared

    @State private var pinnedItems: [ClipboardItem] = []
    @State private var newBundleID: String = ""
    @State private var newRegexPattern: String = ""
    @State private var invalidRegexError: Bool = false
    @State private var diskUsageText: String = ""
    @State private var editingPinnedItem: ClipboardItem?
    @State private var editingPinnedText: String = ""

    private var subTabs: [SubTabItem] {
        [
            SubTabItem(id: 0, title: L10n("settings.subtab.general"), icon: "gearshape.fill"),
            SubTabItem(id: 1, title: L10n("settings.subtab.storage"), icon: "internaldrive.fill"),
            SubTabItem(id: 2, title: L10n("settings.subtab.appearance"), icon: "paintpalette.fill"),
            SubTabItem(id: 3, title: L10n("settings.subtab.pins"), icon: "pin.fill"),
            SubTabItem(id: 4, title: L10n("settings.subtab.privacy"), icon: "lock.shield.fill")
        ]
    }

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SubTabBar(items: subTabs, selectedTab: $navState.clipboardSubTab)

            VStack(spacing: 16) {
                switch navState.clipboardSubTab {
                case 0:
                    generalSection
                case 1:
                    storageSection
                case 2:
                    appearanceSection
                case 3:
                    pinsSection
                case 4:
                    privacySection
                default:
                    EmptyView()
                }
            }
        }
    }

    // MARK: - 1. Chung (General)

    private var generalSection: some View {
        VStack(spacing: 16) {
            SettingsGroup(title: L10n("clipboard.section.management")) {
                SettingsRow(
                    title: L10n("clipboard.option.enableMonitor"),
                    subtitle: L10n("clipboard.option.enableMonitorDesc")
                ) {
                    Toggle("", isOn: $clipboardSettings.isEnabled)
                        .toggleStyle(.switch)
                        .onChange(of: clipboardSettings.isEnabled) { _, newValue in
                            if newValue {
                                ClipboardFeature.shared.start()
                            } else {
                                ClipboardFeature.shared.stop()
                            }
                        }
                }

                SettingsRow(
                    title: L10n("clipboard.option.shortcut"),
                    subtitle: L10n("clipboard.option.shortcutDesc")
                ) {
                    ShortcutPickerView(
                        preset: $shortcutSettings.clipboardPreset,
                        shortcut: $shortcutSettings.clipboardShortcut,
                        presets: ShortcutSettings.clipboardPresets,
                        target: .clipboard
                    )
                }

                SettingsRow(
                    title: L10n("clipboard.option.searchType"),
                    subtitle: L10n("clipboard.option.searchTypeDesc"),
                    showDivider: false
                ) {
                    SKeyDropdown(
                        selection: $clipboardSettings.searchMode,
                        options: [
                            SKeyDropdownOption("Fuzzy", title: L10n("clipboard.search.fuzzy")),
                            SKeyDropdownOption("Exact", title: L10n("clipboard.search.exact"))
                        ],
                        width: 150
                    )
                }
            }

            SettingsGroup(title: L10n("clipboard.section.pasteActions")) {
                SettingsRow(
                    title: L10n("clipboard.option.autoPaste"),
                    subtitle: L10n("clipboard.option.autoPasteDesc"),
                    showDivider: true
                ) {
                    Toggle("", isOn: $clipboardSettings.autoPaste)
                        .toggleStyle(.switch)
                }

                SettingsRow(
                    title: L10n("clipboard.option.plainText"),
                    subtitle: L10n("clipboard.option.plainTextDesc"),
                    showDivider: true
                ) {
                    HStack(spacing: 8) {
                        KeyCapBadge("⇧⏎")
                        Toggle("", isOn: $clipboardSettings.pasteAsPlainText)
                            .toggleStyle(.switch)
                    }
                }

                SettingsRow(
                    title: L10n("clipboard.option.cycleMode"),
                    subtitle: L10n("clipboard.option.cycleModeDesc"),
                    showDivider: false
                ) {
                    Toggle("", isOn: $clipboardSettings.cycleModeEnabled)
                        .toggleStyle(.switch)
                }
            }
        }
    }

    // MARK: - 2. Lưu trữ (Storage)

    private var storageSection: some View {
        VStack(spacing: 16) {
            SettingsGroup(title: L10n("clipboard.section.dataTypes")) {
                SettingsRow(
                    title: L10n("clipboard.option.saveText"),
                    subtitle: L10n("clipboard.option.saveTextDesc")
                ) {
                    Toggle("", isOn: $clipboardSettings.saveText)
                        .toggleStyle(.switch)
                }

                SettingsRow(
                    title: L10n("clipboard.option.saveImages"),
                    subtitle: L10n("clipboard.option.saveImagesDesc"),
                    showDivider: true
                ) {
                    Toggle("", isOn: $clipboardSettings.saveImages)
                        .toggleStyle(.switch)
                }

                SettingsRow(
                    title: L10n("clipboard.option.autoExpireOTP"),
                    subtitle: L10n("clipboard.option.autoExpireOTPDesc"),
                    showDivider: false
                ) {
                    Toggle("", isOn: $clipboardSettings.autoExpireOTP)
                        .toggleStyle(.switch)
                }
            }

            SettingsGroup(title: L10n("clipboard.section.limits")) {
                SettingsRow(
                    title: L10n("clipboard.option.maxItems"),
                    subtitle: L10n("clipboard.option.maxItemsDesc")
                ) {
                    HStack(spacing: 8) {
                        Slider(
                            value: Binding(
                                get: { Double(clipboardSettings.historyLimit) },
                                set: { clipboardSettings.historyLimit = Int($0) }
                            ),
                            in: 50...1000,
                            step: 50
                        )
                        .frame(width: 130)

                        Text("\(clipboardSettings.historyLimit)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                            .frame(width: 44, alignment: .trailing)
                    }
                }

                SettingsRow(
                    title: L10n("clipboard.option.sortOrder"),
                    subtitle: L10n("clipboard.option.sortOrderDesc"),
                    showDivider: true
                ) {
                    SKeyDropdown(
                        selection: $clipboardSettings.sortOrder,
                        options: [
                            SKeyDropdownOption(.lastCopiedAt, title: L10n("preview.lastCopyTime")),
                            SKeyDropdownOption(.firstCopiedAt, title: L10n("preview.firstCopyTime")),
                            SKeyDropdownOption(.numberOfCopies, title: L10n("clipboard.sort.copies"))
                        ],
                        width: 170
                    )
                }

                SettingsRow(
                    title: L10n("clipboard.storage.diskUsage"),
                    showDivider: false
                ) {
                    Text(diskUsageText)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                }
            }
            .task {
                refreshDiskUsage()
            }

            Button(role: .destructive) {
                Task {
                    try? await ClipboardFeature.shared.store.clearAll()
                    refreshDiskUsage()
                }
            } label: {
                Text(L10n("clipboard.action.clearAll"))
            }
            .buttonStyle(SKeyButtonStyle(.destructive, fullWidth: true))
        }
    }

    // MARK: - 3. Giao diện (Appearance)

    private var appearanceSection: some View {
        VStack(spacing: 16) {
            SettingsGroup(title: L10n("clipboard.section.position")) {
                SettingsRow(title: L10n("clipboard.option.popupPosition")) {
                    SKeyDropdown(
                        selection: $clipboardSettings.popupPosition,
                        options: [
                            SKeyDropdownOption(.cursor, title: L10n("clipboard.pos.cursor")),
                            SKeyDropdownOption(.statusItem, title: L10n("clipboard.pos.statusItem"))
                        ],
                        width: 160
                    )
                }

                SettingsRow(title: L10n("clipboard.option.pinLocation")) {
                    SKeyDropdown(
                        selection: $clipboardSettings.pinTo,
                        options: [
                            SKeyDropdownOption(.top, title: L10n("clipboard.pin.top")),
                            SKeyDropdownOption(.bottom, title: L10n("clipboard.pin.bottom"))
                        ],
                        width: 160
                    )
                }

                SettingsRow(title: L10n("clipboard.option.thumbHeight"), showDivider: false) {
                    HStack(spacing: 8) {
                        Slider(
                            value: Binding(
                                get: { Double(clipboardSettings.imageThumbnailHeight) },
                                set: { clipboardSettings.imageThumbnailHeight = Int($0) }
                            ),
                            in: 30...80,
                            step: 5
                        )
                        .frame(width: 120)

                        Text("\(clipboardSettings.imageThumbnailHeight) px")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            SettingsGroup(title: L10n("clipboard.section.previewAux")) {
                SettingsRow(
                    title: L10n("clipboard.option.hoverPreview"),
                    subtitle: L10n("clipboard.option.hoverPreviewDesc")
                ) {
                    Toggle("", isOn: $clipboardSettings.openPreviewAutomatically)
                        .toggleStyle(.switch)
                }

                SettingsRow(
                    title: L10n("clipboard.option.appIcons"),
                    subtitle: L10n("clipboard.option.appIconsDesc")
                ) {
                    Toggle("", isOn: $clipboardSettings.showApplicationIcons)
                        .toggleStyle(.switch)
                }

                SettingsRow(
                    title: L10n("clipboard.option.colorSwatch"),
                    subtitle: L10n("clipboard.option.colorSwatchDesc"),
                    showDivider: true
                ) {
                    Toggle("", isOn: $clipboardSettings.showHexColorSwatch)
                        .toggleStyle(.switch)
                }

                SettingsRow(
                    title: L10n("clipboard.option.showInvisibles"),
                    subtitle: L10n("clipboard.option.showInvisiblesDesc"),
                    showDivider: false
                ) {
                    Toggle("", isOn: $clipboardSettings.showInvisibleCharacters)
                        .toggleStyle(.switch)
                }
            }
        }
    }

    // MARK: - 4. Mục đã ghim (Pins)

    private var pinsSection: some View {
        SettingsGroup(title: L10n("clipboard.section.pinsTitle")) {
            if pinnedItems.isEmpty {
                VStack(spacing: 12) {
                    Image(skeyIcon: "pin", size: 16)
                        .foregroundColor(.secondary)
                        .frame(width: 44, height: 44)
                        .background(Color.primary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    Text(L10n("clipboard.pins.empty"))
                        .font(.system(size: 13, weight: .semibold))
                    Text(L10n("clipboard.pins.desc"))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else {
                ForEach(Array(pinnedItems.enumerated()), id: \.element.id) { idx, item in
                    SettingsRow(
                        title: item.previewText.isEmpty ? L10n(.previewImage) : item.previewText,
                        subtitle: item.sourceBundleID,
                        showDivider: idx < pinnedItems.count - 1
                    ) {
                        HStack(spacing: 8) {
                            Button {
                                movePinnedItem(at: idx, offset: -1)
                            } label: {
                                Image(skeyIcon: "chevron.up", size: 16)
                            }
                            .buttonStyle(SKeyButtonStyle(.secondary))
                            .controlSize(.small)
                            .disabled(idx == 0)

                            Button {
                                movePinnedItem(at: idx, offset: 1)
                            } label: {
                                Image(skeyIcon: "chevron.down", size: 16)
                            }
                            .buttonStyle(SKeyButtonStyle(.secondary))
                            .controlSize(.small)
                            .disabled(idx == pinnedItems.count - 1)

                            if item.contentType == .plainText || item.contentType == .richText {
                                Button {
                                    editingPinnedText = item.textContent ?? item.previewText
                                    editingPinnedItem = item
                                } label: {
                                    Text(L10n("clipboard.pins.edit"))
                                        .font(.system(size: 11))
                                }
                                .buttonStyle(SKeyButtonStyle(.secondary))
                                .controlSize(.small)
                            }

                            Button {
                                Task {
                                    let payload = await ClipboardFeature.shared.store.loadPayloadData(for: item)
                                    await MainActor.run {
                                        ClipboardMonitor.copyToPasteboard(item, payloadData: payload)
                                    }
                                }
                            } label: {
                                Image(skeyIcon: "doc.on.doc", size: 16)
                            }
                            .buttonStyle(SKeyButtonStyle(.secondary))
                            .controlSize(.small)

                            Button {
                                Task {
                                    try? await ClipboardFeature.shared.store.togglePin(itemID: item.id)
                                    await reloadPinnedItems()
                                }
                            } label: {
                                Text(L10n("clipboard.pins.unpin"))
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(SKeyButtonStyle(.secondary))
                            .controlSize(.small)
                        }
                    }
                }
            }
        }
        .task {
            await reloadPinnedItems()
        }
        .sheet(item: $editingPinnedItem) { item in
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n("clipboard.pins.edit"))
                    .font(.headline)

                MacroTextArea(text: $editingPinnedText, minHeight: 160)
                    .frame(minWidth: 360)

                HStack {
                    Spacer()
                    Button(L10n("clipboard.pins.save")) {
                        let updatedText = editingPinnedText
                        editingPinnedItem = nil
                        Task {
                            try? await ClipboardFeature.shared.store.updateTextContent(itemID: item.id, newText: updatedText)
                            await reloadPinnedItems()
                        }
                    }
                    .buttonStyle(SKeyButtonStyle(.primary))
                    .disabled(editingPinnedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(16)
            .skeyCard()
        }
    }

    private func refreshDiskUsage() {
        let bytes = ClipboardStore.calculateDiskUsageBytes()
        diskUsageText = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private func movePinnedItem(at index: Int, offset: Int) {
        let target = index + offset
        guard pinnedItems.indices.contains(index), pinnedItems.indices.contains(target) else { return }
        pinnedItems.swapAt(index, target)
        let ids = pinnedItems.map(\.id)
        Task {
            await ClipboardFeature.shared.store.reorderPinned(ids: ids)
        }
    }

    private func reloadPinnedItems() async {
        let items = (try? await ClipboardFeature.shared.store.fetchHistory(matching: "")) ?? []
        await MainActor.run {
            pinnedItems = items.filter(\.isPinned)
        }
    }

    // MARK: - 5. Bảo mật & Loại trừ (Privacy)

    private var privacySection: some View {
        VStack(spacing: 16) {
            SettingsGroup(title: L10n("clipboard.section.privacy")) {
                ForEach([
                    ("1Password", "com.1password.1password", "lock.shield.fill"),
                    ("Bitwarden", "com.bitwarden.desktop", "shield.checkered"),
                    ("Keychain Access", "com.apple.keychainaccess", "key.fill"),
                    ("KeePassXC", "org.keepassxc.keepassxc", "lock.fill")
                ], id: \.1) { name, bundleID, icon in
                    SettingsRow(
                        title: name,
                        subtitle: bundleID,
                        showDivider: bundleID != "org.keepassxc.keepassxc"
                    ) {
                        HStack(spacing: 8) {
                            Image(skeyIcon: icon, size: 16)
                                .foregroundColor(.secondary)
                            Text(L10n("clipboard.status.protected"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
            }

            SettingsGroup(title: L10n("clipboard.privacy.customApps")) {
                HStack(spacing: 8) {
                    SKeyTextField(L10n("clipboard.privacy.bundlePlaceholder"), text: $newBundleID, isMonospaced: true) {
                        addExcludedBundleID()
                    }

                    Button(L10n("clipboard.privacy.add")) {
                        addExcludedBundleID()
                    }
                    .buttonStyle(SKeyButtonStyle(.primary))
                    .disabled(newBundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                ForEach(Array(clipboardSettings.excludedAppBundleIDs.enumerated()), id: \.element) { idx, bundleID in
                    SettingsRow(
                        title: bundleID,
                        showDivider: idx < clipboardSettings.excludedAppBundleIDs.count - 1
                    ) {
                        Button {
                            clipboardSettings.removeExcludedApp(bundleID)
                        } label: {
                            Image(skeyIcon: "trash", size: 16)
                                .foregroundColor(.red.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            SettingsGroup(title: L10n("clipboard.privacy.regexTitle")) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        SKeyTextField(L10n("clipboard.privacy.regexPlaceholder"), text: $newRegexPattern, isMonospaced: true) {
                            addIgnoredRegex()
                        }
                        .onChange(of: newRegexPattern) { _, _ in
                            invalidRegexError = false
                        }

                        Button(L10n("clipboard.privacy.add")) {
                            addIgnoredRegex()
                        }
                        .buttonStyle(SKeyButtonStyle(.primary))
                        .disabled(newRegexPattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    if invalidRegexError {
                        Text(L10n("clipboard.privacy.invalidRegex"))
                            .font(.system(size: 11))
                            .foregroundColor(.red)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                ForEach(Array(clipboardSettings.ignoredTextPatterns.enumerated()), id: \.element) { idx, pattern in
                    SettingsRow(
                        title: pattern,
                        showDivider: idx < clipboardSettings.ignoredTextPatterns.count - 1
                    ) {
                        Button {
                            clipboardSettings.removeIgnoredPattern(pattern)
                        } label: {
                            Image(skeyIcon: "trash", size: 16)
                                .foregroundColor(.red.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func addExcludedBundleID() {
        let trimmed = newBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        clipboardSettings.addExcludedApp(trimmed)
        newBundleID = ""
    }

    private func addIgnoredRegex() {
        let trimmed = newRegexPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard (try? NSRegularExpression(pattern: trimmed)) != nil else {
            invalidRegexError = true
            return
        }
        invalidRegexError = false
        clipboardSettings.addIgnoredPattern(trimmed)
        newRegexPattern = ""
    }
}
