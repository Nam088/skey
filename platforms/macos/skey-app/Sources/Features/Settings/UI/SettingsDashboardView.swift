import AppKit
import SwiftUI

// MARK: - MainTab Enum with Colored Icon Badges & Localization

public enum MainTab: String, CaseIterable, Identifiable {
    case keyboard
    case clipboard
    case snippets
    case tools
    case ai
    case general
    case about

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .keyboard:  return L10n("settings.tab.keyboard")
        case .clipboard: return L10n("settings.tab.clipboard")
        case .snippets:  return L10n("settings.tab.snippets")
        case .tools:     return L10n("settings.tab.tools")
        case .ai:        return L10n("settings.tab.ai")
        case .general:   return L10n("settings.tab.general")
        case .about:     return L10n("settings.tab.about")
        }
    }

    public var icon: String {
        switch self {
        case .keyboard:  return "keyboard.fill"
        case .clipboard: return "doc.on.clipboard.fill"
        case .snippets:  return "bolt.fill"
        case .tools:     return "character.book.closed.fill"
        case .ai:        return "sparkles"
        case .general:   return "slider.horizontal.3"
        case .about:     return "info.circle.fill"
        }
    }

    public var badgeColor: Color {
        switch self {
        case .keyboard:  return Color(red: 0.15, green: 0.37, blue: 0.77)
        case .clipboard: return Color(red: 0.31, green: 0.32, blue: 0.73)
        case .snippets:  return Color(red: 0.72, green: 0.37, blue: 0.10)
        case .tools:     return Color(red: 0.12, green: 0.46, blue: 0.31)
        case .ai:        return Color(red: 0.53, green: 0.27, blue: 0.68)
        case .general:   return Color(red: 0.70, green: 0.25, blue: 0.43)
        case .about:     return Color(red: 0.05, green: 0.43, blue: 0.56)
        }
    }

    public var subtitle: String {
        switch self {
        case .keyboard:  return L10n("settings.tab.keyboard.subtitle")
        case .clipboard: return L10n("settings.tab.clipboard.subtitle")
        case .snippets:  return L10n("settings.tab.snippets.subtitle")
        case .tools:     return L10n("settings.tab.tools.subtitle")
        case .ai:        return L10n("settings.tab.ai.subtitle")
        case .general:   return L10n("settings.tab.general.subtitle")
        case .about:     return L10n("settings.tab.about.subtitle")
        }
    }
}

// MARK: - SettingsDashboardView

public struct SettingsDashboardView: View {
    @ObservedObject var loc = LocalizationService.shared
    @ObservedObject var navState = SettingsNavigationState.shared
    @ObservedObject var generalSettings = AppSettings.shared.general
    @ObservedObject var keyboardSettings = AppSettings.shared.keyboard
    @ObservedObject var updater = UpdateCheckerService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredTab: MainTab?

    public init() {}

    private var searchResults: [SettingSearchItem] {
        navState.search(query: navState.searchText)
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Left Floating Sidebar Card
            VStack(spacing: 12) {
                // Sidebar Header Profile
                sidebarHeader
                    .padding(.horizontal, 16)
                    .padding(.top, 36)

                // Search Bar in Sidebar (Unified SKeySearchField)
                SKeySearchField(L10n("settings.search.placeholder"), text: $navState.searchText)
                    .padding(.horizontal, 12)

                // Sidebar Navigation Content
                if !navState.searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                    // Search Results List
                    if searchResults.isEmpty {
                        VStack(spacing: 8) {
                            Spacer()
                            Image(skeyIcon: "questionmark.folder", size: 22)
                                .foregroundColor(.secondary.opacity(0.7))
                            Text(L10n("clipboard.noMatches"))
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 4) {
                                ForEach(searchResults) { item in
                                    Button {
                                        navState.navigate(to: item.tab, subTab: item.subTab)
                                    } label: {
                                        HStack(spacing: 12) {
                                            sidebarIcon(item.icon, tab: item.tab)

                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(item.title)
                                                    .font(.system(size: 13, weight: .medium))
                                                    .foregroundColor(.primary)
                                                    .lineLimit(1)

                                                HStack(spacing: 4) {
                                                    Text(item.tab.title)
                                                        .font(.system(size: 11, weight: .medium))
                                                        .foregroundColor(.secondary)

                                                    if !item.subTabTitle.isEmpty {
                                                        Text("/")
                                                            .font(.system(size: 11))
                                                            .foregroundColor(.secondary.opacity(0.6))
                                                        Text(item.subTabTitle)
                                                            .font(.system(size: 11))
                                                            .foregroundColor(.secondary)
                                                    }
                                                }
                                            }
                                            Spacer()
                                            Image(skeyIcon: "chevron.right", size: 16)
                                                .foregroundColor(.secondary.opacity(0.5))
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 12)
                        }
                    }
                } else {
                    // Clean Custom Sidebar Navigation List (macOS 26 Liquid Glass)
                    ScrollView {
                        SKeyGlassGroup(spacing: 4) {
                            VStack(spacing: 4) {
                                ForEach(MainTab.allCases) { tab in
                                    let isSelected = navState.selectedTab == tab
                                    let isHovered = hoveredTab == tab
                                    Button {
                                        navState.selectedTab = tab
                                    } label: {
                                        HStack(spacing: 12) {
                                            sidebarIcon(tab.icon, tab: tab)

                                            Text(tab.title)
                                                .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                                                .foregroundColor(isSelected ? .primary : .primary.opacity(0.85))

                                            Spacer()
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .modifier(SidebarRowGlassModifier(isSelected: isSelected, isHovered: isHovered))
                                    }
                                    .buttonStyle(.plain)
                                    .onHover { hovering in
                                        hoveredTab = hovering ? tab : (hoveredTab == tab ? nil : hoveredTab)
                                    }
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.top, 4)
                        }
                    }
                }

                Spacer(minLength: 0)

                // Sidebar Footer (Engine & Version)
                VStack(spacing: 0) {
                    Divider()
                        .opacity(0.75)
                        .padding(.horizontal, 12)

                    HStack {
                        Text("Engine")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("v\(updater.currentVersion)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(NSColor.controlBackgroundColor).opacity(0.35))
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color(NSColor.separatorColor).opacity(0.45), lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 2)
            .frame(width: 232)
            .padding(.leading, 10)
            .padding(.vertical, 10)

            // Right Open Detail Canvas (Unified with Window Backdrop)
            VStack(alignment: .leading, spacing: 0) {
                // Main Header Area (Clean Title + Live Input Mode Status Pill)
                HStack(alignment: .center) {
                    Text(navState.selectedTab.title)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.primary)

                    Spacer()

                    // Live Input Mode Pill (Click to toggle VI/EN)
                    Button {
                        let next = !keyboardSettings.isVietnamese
                        keyboardSettings.isVietnamese = next
                        EventTapManager.shared.setLanguage(vietnamese: next)
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(keyboardSettings.isVietnamese ? Color.green : Color.secondary.opacity(0.6))
                                .frame(width: 7, height: 7)

                            Text(keyboardSettings.isVietnamese ? "Vietnamese · Active" : "English · Active")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(.primary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .skeyGlassSurface(in: Capsule(), interactive: true)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 12)

                // Detail Content Area
                ScrollView {
                    HStack {
                        Group {
                            switch navState.selectedTab {
                            case .keyboard:
                                KeyboardSettingsTab()
                            case .clipboard:
                                ClipboardSettingsTab()
                            case .snippets:
                                SnippetsSettingsTab()
                            case .tools:
                                ToolsSettingsTab()
                            case .ai:
                                AISettingsTab()
                            case .general:
                                GeneralSettingsTab()
                            case .about:
                                AboutSettingsTab()
                            }
                        }
                        .frame(maxWidth: 640, alignment: .leading)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 24)
                }
                .background(SlimScrollViewConfigurator())
                .scrollIndicators(.automatic)
            }
            .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(Color(NSColor.windowBackgroundColor))
        .frame(minWidth: 760, idealWidth: 860, minHeight: 540, idealHeight: 620)
        .tint(SKeyTheme.accent)
        .preferredColorScheme(generalSettings.appTheme.colorScheme)
    }

    private func sidebarIcon(_ icon: String, tab: MainTab) -> some View {
        let tile = RoundedRectangle(cornerRadius: 7, style: .continuous)

        return Image(skeyIcon: icon, size: 18)
            .foregroundStyle(.white)
            .frame(width: 26, height: 26)
            .background {
                tile.fill(tab.badgeColor)
                    .overlay {
                        tile.fill(
                            LinearGradient(
                                colors: [.white.opacity(0.14), .black.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }
                    .overlay { tile.strokeBorder(.white.opacity(0.20), lineWidth: 1) }
                    .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
            }
            .accessibilityHidden(true)
    }

    // MARK: - Sidebar Header Profile

    private var sidebarHeader: some View {
        HStack(spacing: 12) {
            SKeyLogoView(size: 28)

            Text("SKey")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.primary)

            Spacer()
        }
    }
}

// MARK: - Sidebar Row Liquid Glass Modifier (Pure Translucent Glass)

private struct SidebarRowGlassModifier: ViewModifier {
    let isSelected: Bool
    let isHovered: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        if isSelected {
            content.skeyGlassSurface(in: shape, interactive: true)
        } else {
            content.background(
                shape.fill(isHovered ? Color.primary.opacity(0.05) : Color.clear)
            )
        }
    }
}

// MARK: - SlimScrollViewConfigurator (Forces modern overlay slim scrollbar)

private struct SlimScrollViewConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let scrollView = view.enclosingScrollView {
                scrollView.scrollerStyle = .overlay
                scrollView.verticalScroller?.controlSize = .small
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let scrollView = nsView.enclosingScrollView {
            scrollView.scrollerStyle = .overlay
            scrollView.verticalScroller?.controlSize = .small
        }
    }
}

