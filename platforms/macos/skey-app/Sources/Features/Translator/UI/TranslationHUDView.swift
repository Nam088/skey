import AppKit
import SwiftUI

// MARK: - TranslationHUDView

public struct TranslationHUDView: View {
    @ObservedObject var translatorSettings = AppSettings.shared.translator
    @ObservedObject var loc = LocalizationService.shared

    @State private var sourceText: String = ""
    @State private var translatedText: String = ""
    @State private var sourceLang: String = "auto"
    @State private var targetLang: String = "vi"
    @State private var isTranslating: Bool = false
    @State private var engineUsed: TranslationEngineType?
    @State private var latencyMs: Double = 0
    @State private var errorMessage: String?
    @State private var copyFeedback: Bool = false

    @FocusState private var isInputFocused: Bool

    public let initialText: String?
    public let onClose: () -> Void

    public init(initialText: String? = nil, onClose: @escaping () -> Void = {}) {
        self.initialText = initialText
        self.onClose = onClose
    }

    private var supportedLanguages: [(String, String)] {
        [
            ("vi", L10n("lang.vi")),
            ("en", L10n("lang.en")),
            ("ja", L10n("lang.ja")),
            ("zh", L10n("lang.zh")),
            ("ko", L10n("lang.ko")),
            ("fr", L10n("lang.fr")),
            ("de", L10n("lang.de"))
        ]
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header Bar with Language Switcher & Swap
            headerBar

            Divider().opacity(0.75)

            // Main Content Area (Spacious & Scrollable)
            VStack(spacing: 12) {
                // Source Input Section
                sourceInputSection

                // Output Result Section (Scrollable)
                if isTranslating {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text(L10n("hud.translator.translating"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 88)
                    .skeyCard()
                } else if let error = errorMessage {
                    HStack(spacing: 8) {
                        Image(skeyIcon: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text(error)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .skeyCard()
                } else if !translatedText.isEmpty {
                    translatedOutputSection
                }
            }
            .padding(16)

            Divider().opacity(0.75)

            // Bottom Action Bar
            bottomActionBar
        }
        .frame(width: 560)
        .skeyGlassSurface(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .tint(SKeyTheme.accent)
        .onAppear {
            self.isInputFocused = true
            if let initial = initialText, !initial.isEmpty {
                self.sourceText = initial
                self.performTranslation()
            }
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack(spacing: 8) {
            // Close Button (macOS convention: controls on the left)
            Button {
                onClose()
            } label: {
                Image(skeyIcon: "xmark.circle.fill", size: 17)
                    .foregroundColor(.secondary)
            }
            .buttonStyle(SKeyButtonStyle(.secondary, isSquare: true))

            // App Branding Icon & Title
            SKeyIconBadge("globe", color: SKeyTheme.accent)

            Text(L10n("hud.translator.title"))
                .font(.system(size: 13, weight: .semibold))

            Spacer()

            // Language Selector Bar (Liquid Glass Dropdowns)
            HStack(spacing: 8) {
                // Source Language Dropdown
                SKeyDropdown(
                    selection: $sourceLang,
                    options: [SKeyDropdownOption("auto", title: L10n("hud.translator.auto"))]
                        + supportedLanguages.map { SKeyDropdownOption($0.0, title: $0.1) },
                    width: 116
                )

                // Swap Languages Button
                Button {
                    swapLanguages()
                } label: {
                    Image(skeyIcon: "arrow.left.arrow.right", size: 16)
                }
                .buttonStyle(SKeyButtonStyle(.secondary, isSquare: true))
                .help(L10n("hud.translator.swapLangs"))
                .accessibilityLabel(L10n("hud.translator.swapLangs"))

                // Target Language Dropdown
                SKeyDropdown(
                    selection: $targetLang,
                    options: supportedLanguages.map { SKeyDropdownOption($0.0, title: $0.1) },
                    width: 116
                )
                .onChange(of: targetLang) { _, _ in
                    if !sourceText.isEmpty {
                        performTranslation()
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Source Input Section (Scrollable & Clean)

    private var sourceInputSection: some View {
        VStack(spacing: 4) {
            SKeyMultilineTextField(
                L10n("hud.translator.placeholder"),
                text: $sourceText,
                focus: $isInputFocused
            )

            // Mini utility bar below input
            HStack(spacing: 12) {
                // Character counter
                if !sourceText.isEmpty {
                    Text("\(sourceText.count) \(L10n("hud.translator.chars"))")
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                }

                Spacer()

                // Paste button
                Button {
                    if let str = NSPasteboard.general.string(forType: .string), !str.isEmpty {
                        sourceText = str
                        performTranslation()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(skeyIcon: "doc.on.clipboard", size: 16)
                            .foregroundStyle(.primary.opacity(0.75))
                        Text(L10n("hud.translator.paste"))
                    }
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)

                // Clear button
                if !sourceText.isEmpty {
                    Button {
                        sourceText = ""
                        translatedText = ""
                        errorMessage = nil
                    } label: {
                        HStack(spacing: 4) {
                            Image(skeyIcon: "trash", size: 16)
                                .foregroundStyle(.red.opacity(0.85))
                            Text(L10n("hud.translator.clear"))
                        }
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 4)
        }
    }

    // MARK: - Translated Output Section (Scrollable & Clear Typography)

    private var translatedOutputSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header with Engine Metadata & Copy Action
            HStack {
                if let engine = engineUsed {
                    HStack(spacing: 8) {
                        Image(skeyIcon: engine.icon, size: 16)
                        Text("\(engine.displayName) · \(String(format: "%.0f", latencyMs)) ms")
                            .font(.system(size: 11, weight: .medium))
                            .monospacedDigit()
                    }
                    .foregroundColor(.secondary)
                }

                Spacer()

                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(translatedText, forType: .string)
                    copyFeedback = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copyFeedback = false
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(skeyIcon: copyFeedback ? "checkmark" : "doc.on.doc", size: 16)
                            .foregroundStyle(.primary.opacity(0.75))
                        Text(copyFeedback ? L10n("hud.translator.copied") : L10n("hud.translator.copy"))
                    }
                    .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(SKeyButtonStyle(.secondary))
            }

            // Scrollable Output Box
            ScrollView(.vertical) {
                Text(translatedText)
                    .font(.system(size: 13, weight: .regular))
                    .lineSpacing(4)
                    .foregroundColor(.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .frame(minHeight: 84, maxHeight: 152)
            .padding(12)
            .skeyCard()
        }
    }

    // MARK: - Bottom Action Bar

    private var bottomActionBar: some View {
        HStack {
            Text(L10n("hud.translator.escHint"))
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            Spacer()

            Button {
                performTranslation()
            } label: {
                HStack(spacing: 4) {
                    Image(skeyIcon: "arrow.triangle.2.circlepath")
                    Text(L10n("hud.translator.translateNow"))
                }
                .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(SKeyButtonStyle(.primary))
            .disabled(sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isTranslating)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - Actions

    private func swapLanguages() {
        if sourceLang == "auto" {
            sourceLang = "vi"
            targetLang = "en"
        } else {
            let temp = sourceLang
            sourceLang = targetLang
            targetLang = temp
        }

        if !translatedText.isEmpty {
            let prevResult = translatedText
            sourceText = prevResult
            translatedText = ""
            performTranslation()
        }
    }

    private func performTranslation() {
        let text = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        isTranslating = true
        errorMessage = nil

        Task {
            do {
                let res = try await TranslationService.shared.translate(
                    text: text,
                    from: sourceLang,
                    to: targetLang
                )
                await MainActor.run {
                    self.translatedText = res.translatedText
                    self.engineUsed = res.engineUsed
                    self.latencyMs = res.latencyMs
                    self.isTranslating = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = "\(L10n("hud.translator.error")) \(error.localizedDescription)"
                    self.isTranslating = false
                }
            }
        }
    }
}
