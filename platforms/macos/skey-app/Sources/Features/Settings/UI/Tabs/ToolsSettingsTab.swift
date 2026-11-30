import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - EngineDropDelegate for Drag & Drop Reordering

struct EngineDropDelegate: DropDelegate {
    let item: TranslationEngineConfig
    let translatorSettings: TranslatorSettings
    @Binding var draggingItem: TranslationEngineConfig?
    let reduceMotion: Bool

    func dropEntered(info: DropInfo) {
        guard let dragging = draggingItem, dragging.id != item.id else { return }
        let currentList = translatorSettings.engines
        guard let from = currentList.firstIndex(where: { $0.id == dragging.id }),
              let to = currentList.firstIndex(where: { $0.id == item.id }) else { return }

        if from != to {
            withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion)) {
                var updated = currentList
                updated.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
                translatorSettings.engines = updated
            }
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingItem = nil
        return true
    }
}

// MARK: - QuickActionButton Component (With Smooth Hover Effect)

public struct QuickActionButton: View {
    public let title: String
    public let icon: String
    public let action: () -> Void

    @State private var isHovered: Bool = false

    public init(title: String, icon: String, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SKeyIconBadge(icon, color: SKeyTheme.accent, size: 24)

                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.primary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                Image(skeyIcon: "chevron.right", size: 16)
                    .foregroundColor(.secondary.opacity(isHovered ? 0.75 : 0.35))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(NSColor.controlBackgroundColor).opacity(isHovered ? 0.95 : 0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(
                        Color(NSColor.separatorColor).opacity(isHovered ? 0.55 : 0.3),
                        lineWidth: 1
                    )
            )
            .animation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.14), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - ToolsSettingsTab

public struct ToolsSettingsTab: View {
    @ObservedObject var shortcutSettings = AppSettings.shared.shortcuts
    @ObservedObject var translatorSettings = AppSettings.shared.translator
    @ObservedObject var loc = LocalizationService.shared
    @ObservedObject var navState = SettingsNavigationState.shared

    // Converter State
    @State private var sourceFormat: String = "TCVN3"
    @State private var targetFormat: String = "Unicode"
    @State private var sourceText: String = ""
    @State private var targetText: String = ""
    @State private var isCopied: Bool = false
    @State private var quickActionFeedback: String? = nil

    // Translator Test State
    @State private var testInput: String = "Memory safety and low latency concurrency in SKey."
    @State private var testResult: String = ""
    @State private var testEngineUsed: String = ""
    @State private var testLatency: Double = 0
    @State private var isTestingTranslation: Bool = false
    @State private var testError: String? = nil
    @State private var draggingEngine: TranslationEngineConfig?
    @State private var expandedApiKeyEngineID: String? = nil

    private var subTabs: [SubTabItem] {
        [
            SubTabItem(id: 0, title: L10n("settings.subtab.translator"), icon: "globe.asia.australia.fill"),
            SubTabItem(id: 1, title: L10n("settings.subtab.utilities"), icon: "sparkles.rectangle.stack.fill"),
            SubTabItem(id: 2, title: L10n("settings.subtab.textConverter"), icon: "character.textbox")
        ]
    }

    public init() {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SubTabBar(items: subTabs, selectedTab: $navState.toolsSubTab)

            VStack(spacing: 16) {
                switch navState.toolsSubTab {
                case 0:
                    translatorSection
                case 1:
                    utilitiesSection
                case 2:
                    converterSection
                default:
                    translatorSection
                }
            }
        }
    }

    // MARK: - 0. Dịch nhanh (Translator with Priority Ordering)

    private var translatorSection: some View {
        VStack(spacing: 16) {
            // Card 1: Cài đặt phím tắt & ngôn ngữ
            SettingsGroup(title: L10n("tools.translator.title")) {
                SettingsRow(
                    title: L10n("tools.translator.shortcut"),
                    subtitle: L10n("tools.translator.shortcutDesc"),
                    showDivider: true
                ) {
                    HStack(spacing: 12) {
                        KeyCapBadge("⌥T")

                        Button(L10n("tools.translator.openHUD")) {
                            TranslationHUDController.shared.toggleHUD()
                        }
                        .buttonStyle(SKeyButtonStyle(.primary))
                    }
                }

                SettingsRow(
                    title: L10n("tools.translator.targetLang"),
                    subtitle: L10n("tools.translator.targetLangDesc"),
                    showDivider: false
                ) {
                    SKeyDropdown(
                        selection: $translatorSettings.targetLanguage,
                        options: [
                            SKeyDropdownOption("vi", title: L10n("lang.vi")),
                            SKeyDropdownOption("en", title: L10n("lang.en")),
                            SKeyDropdownOption("ja", title: L10n("lang.ja")),
                            SKeyDropdownOption("zh", title: L10n("lang.zh")),
                            SKeyDropdownOption("ko", title: L10n("lang.ko")),
                            SKeyDropdownOption("fr", title: L10n("lang.fr")),
                            SKeyDropdownOption("de", title: L10n("lang.de"))
                        ],
                        width: 150
                    )
                }
            }

            // Card 2: Thứ tự ưu tiên Nguồn dịch (Priority Reordering)
            SettingsGroup(title: L10n("tools.translator.priorityTitle")) {
                VStack(spacing: 0) {
                    ForEach(Array(translatorSettings.engines.enumerated()), id: \.element.id) { index, engine in
                        enginePriorityRow(index: index, engine: engine)

                        if index < translatorSettings.engines.count - 1 {
                            Divider()
                                .opacity(0.75)
                                .padding(.leading, 16)
                        }
                    }
                }
            }

            // Card 3: Thử nghiệm Dịch trực tiếp
            SettingsGroup(title: L10n("tools.translator.testTitle")) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        SKeyTextField(L10n("tools.translator.testInputPlaceholder"), text: $testInput) {
                            runTestTranslation()
                        }

                        Button {
                            runTestTranslation()
                        } label: {
                            HStack(spacing: 4) {
                                if isTestingTranslation {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Image(skeyIcon: "play.fill")
                                }
                                Text(L10n("tools.translator.testBtn"))
                            }
                            .font(.system(size: 12, weight: .medium))
                        }
                        .buttonStyle(SKeyButtonStyle(.primary))
                        .disabled(isTestingTranslation || testInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    if let err = testError {
                        Text(err)
                            .font(.system(size: 11))
                            .foregroundColor(.red)
                    }

                    if !testResult.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(L10n("tools.translator.testOutput"))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.secondary)

                                Spacer()

                                if !testEngineUsed.isEmpty {
                                    Text("\(testEngineUsed) · \(String(format: "%.0f", testLatency)) ms")
                                        .font(.system(size: 11, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundColor(.secondary)
                                }
                            }

                            Text(testResult)
                                .font(.system(size: 13))
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.primary.opacity(0.04))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    // MARK: - Engine Row Component

    @ViewBuilder
    private func enginePriorityRow(index: Int, engine: TranslationEngineConfig) -> some View {
        let isDragging = draggingEngine?.id == engine.id
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                // Compact Left Cluster: Drag Handle + Priority Index + Engine Icon (total width = 78pt)
                HStack(spacing: 8) {
                    Image(skeyIcon: "line.3.horizontal", size: 16)
                        .foregroundColor(.secondary.opacity(0.75))
                        .frame(width: 18)

                    Text("\(index + 1)")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                        .frame(width: 20, height: 20)
                        .background(Color.primary.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                    SKeyIconBadge(
                        engine.type.icon,
                        color: engine.isEnabled ? engine.type.badgeColor : .secondary
                    )
                }

                // Title & Subtitle
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(engine.type.displayName)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.primary)
                            .lineLimit(1)

                        if engine.type.isFreeNoKeyRequired {
                            Text(L10n("tools.translator.freeBadge"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.green)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.green.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                    }

                    Text(engine.type.subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                // Compact API Key Toggle Button (for non-free engines)
                if !engine.type.isFreeNoKeyRequired {
                    let isExpanded = expandedApiKeyEngineID == engine.id
                    let hasKey = !engine.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    Button {
                        withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.16)) {
                            expandedApiKeyEngineID = isExpanded ? nil : engine.id
                        }
                    } label: {
                        Image(skeyIcon: hasKey ? "key.fill" : "key", size: 16)
                            .foregroundColor(
                                isExpanded
                                    ? SKeyTheme.accent
                                    : (hasKey ? .green : .primary.opacity(0.72))
                            )
                            .frame(width: 26, height: 24)
                            .background(
                                isExpanded
                                    ? SKeyTheme.accent.opacity(0.12)
                                    : (hasKey ? Color.green.opacity(0.10) : Color(NSColor.textBackgroundColor))
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(
                                        isExpanded
                                            ? SKeyTheme.accent.opacity(0.6)
                                            : (hasKey ? Color.green.opacity(0.4) : Color(NSColor.separatorColor).opacity(0.85)),
                                        lineWidth: 1
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .help(L10n("tools.translator.apiKeyPlaceholder"))
                }

                // Unified Compact Up/Down Stepper Control
                HStack(spacing: 0) {
                    Button {
                        withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.16)) {
                            translatorSettings.moveEngineUp(at: index)
                        }
                    } label: {
                        Image(skeyIcon: "chevron.up", size: 16)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(index == 0 ? .secondary.opacity(0.28) : .primary.opacity(0.8))
                    .disabled(index == 0)

                    Divider()
                        .frame(height: 14)

                    Button {
                        withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.16)) {
                            translatorSettings.moveEngineDown(at: index)
                        }
                    } label: {
                        Image(skeyIcon: "chevron.down", size: 16)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(index == translatorSettings.engines.count - 1 ? .secondary.opacity(0.28) : .primary.opacity(0.8))
                    .disabled(index == translatorSettings.engines.count - 1)
                }
                .background(Color(NSColor.textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color(NSColor.separatorColor).opacity(0.85), lineWidth: 0.5)
                )

                // Enable Toggle
                Toggle("", isOn: Binding(
                    get: { engine.isEnabled },
                    set: { translatorSettings.toggleEngine(for: engine.type, isEnabled: $0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
            }

            // Expandable API Key Input (shown on demand when clicking Key button)
            if !engine.type.isFreeNoKeyRequired && expandedApiKeyEngineID == engine.id {
                SKeySecureField(
                    L10n("tools.translator.apiKeyPlaceholder"),
                    text: Binding(
                        get: { engine.apiKey },
                        set: { translatorSettings.updateApiKey(for: engine.type, key: $0) }
                    )
                )
                .padding(.leading, 92)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isDragging ? Color.accentColor.opacity(0.08) : Color.clear)
        )
        .opacity(isDragging ? 0.5 : 1.0)
        .onDrag {
            self.draggingEngine = engine
            return NSItemProvider(object: engine.id as NSString)
        }
        .onDrop(
            of: [.text],
            delegate: EngineDropDelegate(
                item: engine,
                translatorSettings: translatorSettings,
                draggingItem: $draggingEngine,
                reduceMotion: reduceMotion
            )
        )
    }

    private func runTestTranslation() {
        let text = testInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        isTestingTranslation = true
        testError = nil

        Task {
            do {
                let res = try await TranslationService.shared.translate(
                    text: text,
                    to: translatorSettings.targetLanguage
                )
                await MainActor.run {
                    self.testResult = res.translatedText
                    self.testEngineUsed = res.engineUsed.displayName
                    self.testLatency = res.latencyMs
                    self.isTestingTranslation = false
                }
            } catch {
                await MainActor.run {
                    self.testError = "\(L10n("tools.translator.errorPrefix")) \(error.localizedDescription)"
                    self.isTestingTranslation = false
                }
            }
        }
    }

    // MARK: - 1. Tiện ích & Vệ sinh (Utilities & Cleaner)

    private var utilitiesSection: some View {
        VStack(spacing: 20) {
            // Card 1: Lau màn hình & Vệ sinh phím
            SettingsGroup(title: L10n("cleaner.title")) {
                SettingsRow(
                    title: L10n("cleaner.title"),
                    subtitle: L10n("cleaner.desc"),
                    showDivider: false
                ) {
                    Button {
                        KeyboardCleanerController.shared.startCleaning()
                    } label: {
                        HStack(spacing: 8) {
                            Image(skeyIcon: "lock.fill")
                            Text(L10n("cleaner.action.start"))
                        }
                        .font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(SKeyButtonStyle(.primary))
                }
            }

            // Card 2: Xử lý nhanh Clipboard & Chuyển mã
            SettingsGroup(title: L10n("tools.section.quickText")) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(L10n("tools.quickText.desc"))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                    // Subsection 1: Chuyển đổi bảng mã (2x2 Grid)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n("tools.quick.encodingHeader"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            quickButton(title: L10n("tools.action.tcvn3ToUnicode"), action: .tcvn3ToUnicode)
                            quickButton(title: L10n("tools.action.unicodeToTcvn3"), action: .unicodeToTcvn3)
                            quickButton(title: L10n("tools.action.vniToUnicode"), action: .vniToUnicode)
                            quickButton(title: L10n("tools.action.unicodeToVni"), action: .unicodeToVni)
                        }
                    }

                    Divider().opacity(0.75)

                    // Subsection 2: Kiểu chữ & Dấu (2x2 Grid)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n("tools.quick.caseHeader"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            quickButton(title: L10n("tools.action.toUppercase"), action: .toUppercase)
                            quickButton(title: L10n("tools.action.toLowercase"), action: .toLowercase)
                            quickButton(title: L10n("tools.action.toTitleCase"), action: .toTitleCase)
                            quickButton(title: L10n("tools.action.removeTones"), action: .removeTones)
                        }
                    }

                    if let feedback = quickActionFeedback {
                        HStack(spacing: 8) {
                            Image(skeyIcon: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text(feedback)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.green)
                        }
                        .transition(.opacity)
                        .padding(.top, 4)
                    }
                }
                .padding(16)
            }
        }
    }

    private func quickButton(title: String, action: TextTransformService.QuickAction) -> some View {
        QuickActionButton(title: title, icon: action.icon) {
            let success = TextTransformService.shared.transformClipboard(action: action)
            if success {
                withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion)) {
                    quickActionFeedback = L10n("tools.quickText.success")
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion)) {
                        quickActionFeedback = nil
                    }
                }
            }
        }
    }

    // MARK: - 2. Chuyển mã văn bản (Text & Code Table Converter)

    private var converterSection: some View {
        VStack(spacing: 16) {
            SettingsGroup(title: L10n("tools.section.converter")) {
                VStack(alignment: .leading, spacing: 16) {
                    // Selector Row
                    HStack(alignment: .bottom, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n("tools.converter.source"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.secondary)

                            SKeyDropdown(
                                selection: $sourceFormat,
                                options: [
                                    SKeyDropdownOption("TCVN3", title: "TCVN3 (ABC)"),
                                    SKeyDropdownOption("VNI", title: "VNI Windows"),
                                    SKeyDropdownOption("Unicode", title: "Unicode")
                                ],
                                width: 156
                            )
                        }

                        Button {
                            swapFormats()
                        } label: {
                            Image(skeyIcon: "arrow.left.arrow.right", size: 16)
                                .foregroundColor(SKeyTheme.accent)
                        }
                        .buttonStyle(SKeyButtonStyle(.secondary))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n("tools.converter.target"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.secondary)

                            SKeyDropdown(
                                selection: $targetFormat,
                                options: [
                                    SKeyDropdownOption("Unicode", title: "Unicode"),
                                    SKeyDropdownOption("TCVN3", title: "TCVN3 (ABC)"),
                                    SKeyDropdownOption("VNI", title: "VNI Windows")
                                ],
                                width: 156
                            )
                        }

                        Spacer()
                    }

                    Divider()
                        .opacity(0.75)

                    // Source Input
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(L10n("tools.converter.input"))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.primary)

                            Spacer()

                            if !sourceText.isEmpty {
                                Text("\(sourceText.count)")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundColor(.secondary)

                                Button {
                                    sourceText = ""
                                    targetText = ""
                                } label: {
                                    Image(skeyIcon: "xmark.circle.fill", size: 16)
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        MacroTextArea(
                            placeholder: L10n("tools.converter.placeholder"),
                            text: $sourceText,
                            minHeight: 88
                        )
                    }

                    // Convert Buttons
                    HStack(spacing: 8) {
                        Button {
                            performConvert()
                        } label: {
                            HStack(spacing: 6) {
                                Image(skeyIcon: "arrow.triangle.2.circlepath")
                                Text(L10n("tools.converter.convert"))
                            }
                        }
                        .buttonStyle(SKeyButtonStyle(.primary))
                        .disabled(sourceText.isEmpty)

                        if !targetText.isEmpty {
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(targetText, forType: .string)
                                isCopied = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                    isCopied = false
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(skeyIcon: isCopied ? "checkmark" : "doc.on.doc")
                                    Text(isCopied ? L10n("tools.converter.copied") : L10n("tools.converter.copy"))
                                }
                            }
                            .buttonStyle(SKeyButtonStyle(.secondary))
                        }

                        Spacer()
                    }

                    // Converted Output
                    if !targetText.isEmpty {
                        Divider()
                            .opacity(0.75)

                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n("tools.converter.output"))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.primary)

                            MacroTextArea(
                                placeholder: "",
                                text: .constant(targetText),
                                minHeight: 88
                            )
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    private func swapFormats() {
        let temp = sourceFormat
        sourceFormat = targetFormat
        targetFormat = temp
        if !targetText.isEmpty {
            sourceText = targetText
            performConvert()
        }
    }

    private func performConvert() {
        guard !sourceText.isEmpty else {
            targetText = ""
            return
        }

        if sourceFormat == "TCVN3" && targetFormat == "Unicode" {
            targetText = TextTransformService.shared.tcvn3ToUnicode(sourceText)
        } else if sourceFormat == "Unicode" && targetFormat == "TCVN3" {
            targetText = TextTransformService.shared.unicodeToTcvn3(sourceText)
        } else if sourceFormat == "VNI" && targetFormat == "Unicode" {
            targetText = TextTransformService.shared.vniToUnicode(sourceText)
        } else if sourceFormat == "Unicode" && targetFormat == "VNI" {
            targetText = TextTransformService.shared.unicodeToVni(sourceText)
        } else {
            targetText = sourceText
        }
    }
}
