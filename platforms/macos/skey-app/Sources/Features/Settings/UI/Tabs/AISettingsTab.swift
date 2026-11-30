import AppKit
import SwiftUI

// MARK: - AISettingsTab

public struct AISettingsTab: View {
    @ObservedObject var shortcutSettings = AppSettings.shared.shortcuts
    @ObservedObject var translatorSettings = AppSettings.shared.translator
    @ObservedObject var loc = LocalizationService.shared
    @ObservedObject var navState = SettingsNavigationState.shared

    private var subTabs: [SubTabItem] {
        [
            SubTabItem(id: 0, title: L10n("settings.subtab.aiModel"), icon: "cpu.fill"),
            SubTabItem(id: 1, title: L10n("settings.subtab.aiPrompts"), icon: "text.bubble.fill"),
            SubTabItem(id: 2, title: L10n("settings.subtab.aiShortcuts"), icon: "command")
        ]
    }

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SubTabBar(items: subTabs, selectedTab: $navState.aiSubTab)

            VStack(spacing: 16) {
                switch navState.aiSubTab {
                case 0:
                    providerSection
                case 1:
                    promptsSection
                case 2:
                    shortcutsSection
                default:
                    EmptyView()
                }
            }
        }
    }

    private var providerSection: some View {
        SettingsGroup(title: L10n("ai.section.provider")) {
            SettingsRow(
                title: L10n("ai.option.service"),
                subtitle: L10n("ai.option.serviceDesc")
            ) {
                SKeyDropdown(
                    selection: $translatorSettings.preferredEngine,
                    options: TranslationEngineType.allCases.map {
                        SKeyDropdownOption($0, title: $0.displayName)
                    },
                    width: 180
                )
            }

            SettingsRow(
                title: L10n("ai.option.apiKey"),
                subtitle: L10n("ai.option.apiKeyDesc"),
                showDivider: false
            ) {
                SKeySecureField("sk-...", text: apiKeyBinding)
                    .frame(width: 200)
            }
        }
    }

    private var apiKeyBinding: Binding<String> {
        Binding(
            get: {
                translatorSettings.engines.first(where: { $0.type == translatorSettings.preferredEngine })?.apiKey ?? ""
            },
            set: { translatorSettings.updateApiKey(for: translatorSettings.preferredEngine, key: $0) }
        )
    }

    private var promptsSection: some View {
        SettingsGroup(title: L10n("ai.section.prompts")) {
            VStack(spacing: 12) {
                SKeyIconBadge("text.bubble", color: SKeyTheme.accent, size: 32)
                Text(L10n("ai.headline"))
                    .font(.system(size: 13, weight: .semibold))
                Text(L10n("ai.headlineDesc"))
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
    }

    private var shortcutsSection: some View {
        SettingsGroup(title: L10n("ai.section.shortcuts")) {
            SettingsRow(
                title: L10n("ai.option.shortcut"),
                subtitle: L10n("ai.option.shortcutDesc"),
                showDivider: false
            ) {
                ShortcutPickerView(
                    preset: $shortcutSettings.aiPreset,
                    shortcut: $shortcutSettings.aiShortcut,
                    presets: ShortcutSettings.aiPresets,
                    target: .ai
                )
            }
        }
    }
}
