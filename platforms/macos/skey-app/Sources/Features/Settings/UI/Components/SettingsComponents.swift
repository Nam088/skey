import AppKit
import SwiftUI

// MARK: - SKey Design Tokens & macOS 26 Liquid Glass Helpers

public enum SKeyTheme {
    /// Single brand accent synchronized with SKeyLogoView (#0A84FF)
    public static let accent = Color(red: 10.0 / 255.0, green: 132.0 / 255.0, blue: 1.0)
    static let separator = Color(NSColor.separatorColor).opacity(0.85)
    static let cardBackground = Color(NSColor.controlBackgroundColor)
    static let inputBackground = Color(NSColor.textBackgroundColor)

    /// Crisp ease-out motion curve, disabled when Reduce Motion is active
    public static func motion(reduceMotion: Bool, duration: Double = 0.16) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: duration)
    }
}

public extension View {
    func skeyCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return self
            .background(SKeyTheme.cardBackground, in: shape)
            .clipShape(shape)
            .overlay { shape.strokeBorder(SKeyTheme.separator, lineWidth: 0.5).allowsHitTesting(false) }
    }

    func skeyField(isFocused: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return self
            .background(SKeyTheme.inputBackground, in: shape)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(isFocused ? SKeyTheme.accent : SKeyTheme.separator, lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
    }

    /// Applies authentic macOS 26 Liquid Glass with a refined translucent material fallback on macOS 14-15.
    @ViewBuilder
    func skeyGlassSurface<S: InsettableShape>(
        in shape: S,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        if #available(macOS 26.0, *) {
            let baseGlass: Glass = tint.map { Glass.regular.tint($0) } ?? .regular
            self.glassEffect(interactive ? baseGlass.interactive() : baseGlass, in: shape)
        } else {
            self
                .background {
                    if let tint {
                        shape.fill(tint.opacity(0.85))
                    } else {
                        shape.fill(.ultraThinMaterial)
                    }
                }
                .overlay(
                    shape.strokeBorder(Color(NSColor.separatorColor).opacity(0.35), lineWidth: 0.5)
                )
        }
    }
}

public struct SKeyGlassGroup<Content: View>: View {
    public let spacing: CGFloat
    public let content: Content

    public init(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

// MARK: - SubTabItem Model

public struct SubTabItem: Identifiable, Equatable {
    public let id: Int
    public let title: String
    public let icon: String

    public init(id: Int, title: String, icon: String) {
        self.id = id
        self.title = title
        self.icon = icon
    }
}

// MARK: - Segmented SubTabBar

private struct SelectedSubTabGlassModifier: ViewModifier {
    let isSelected: Bool
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        if #available(macOS 26.0, *) {
            if isSelected {
                content
                    .overlay {
                        shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                            .allowsHitTesting(false)
                    }
                    .glassEffect(.regular.interactive(), in: shape)
                    .glassEffectID("activeSubTabPill", in: namespace)
                    .glassEffectTransition(.matchedGeometry)
            } else {
                content
            }
        } else {
            content
                .background {
                    if isSelected {
                        shape
                            .strokeBorder(Color.primary.opacity(0.24), lineWidth: 1)
                            .matchedGeometryEffect(id: "activeSubTabPill", in: namespace)
                            .transition(.identity)
                    }
                }
        }
    }
}

public struct SubTabBar: View {
    public let items: [SubTabItem]
    @Binding public var selectedTab: Int
    @Namespace private var pillNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(items: [SubTabItem], selectedTab: Binding<Int>) {
        self.items = items
        self._selectedTab = selectedTab
    }

    public var body: some View {
        let track = RoundedRectangle(cornerRadius: 9, style: .continuous)

        SKeyGlassGroup(spacing: 3) {
            HStack(spacing: 3) {
                ForEach(items) { item in
                    let isSelected = selectedTab == item.id
                    Button(action: {
                        selectedTab = item.id
                    }) {
                        Text(item.title)
                            .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .monospacedDigit()
                            .minimumScaleFactor(0.85)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .modifier(SelectedSubTabGlassModifier(isSelected: isSelected, namespace: pillNamespace))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(3)
            .frame(maxWidth: .infinity)
            .background { track.fill(.ultraThinMaterial).opacity(0.20) }
            .overlay {
                track.strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .animation(SKeyTheme.motion(reduceMotion: reduceMotion), value: selectedTab)
    }
}

// MARK: - Reusable Settings Group Container (Clean Content Layer — No Glass-on-Glass)

public struct SettingsGroup<Content: View>: View {
    public let title: String?
    public let content: Content

    public init(title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title = title {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Color(NSColor.secondaryLabelColor))
                    .padding(.leading, 4)
            }

            VStack(spacing: 0) {
                content
            }
            .skeyCard()
        }
    }
}

// MARK: - Reusable Settings Row

public struct SettingsRow<Control: View>: View {
    public let title: String
    public var subtitle: String?
    public var showDivider: Bool
    public let control: Control

    public init(
        title: String,
        subtitle: String? = nil,
        showDivider: Bool = true,
        @ViewBuilder control: () -> Control
    ) {
        self.title = title
        self.subtitle = subtitle
        self.showDivider = showDivider
        self.control = control()
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.primary)
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 16)
                control
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            if showDivider {
                Divider()
                    .opacity(0.75)
                    .padding(.leading, 16)
            }
        }
    }
}

// MARK: - Unified SKey Dropdown & Glass Button Helpers

public struct SKeyDropdownOption<Value: Hashable>: Identifiable {
    public let value: Value
    public let title: String
    public let icon: String?
    public let selectedTitle: String?
    public var id: Value { value }

    public init(_ value: Value, title: String, icon: String? = nil, selectedTitle: String? = nil) {
        self.value = value
        self.title = title
        self.icon = icon
        self.selectedTitle = selectedTitle
    }
}

public struct SKeyDropdown<Value: Hashable>: View {
    @Binding public var selection: Value
    public let options: [SKeyDropdownOption<Value>]
    public var width: CGFloat?
    @State private var isHovered: Bool = false

    public init(
        selection: Binding<Value>,
        options: [SKeyDropdownOption<Value>],
        width: CGFloat? = nil
    ) {
        self._selection = selection
        self.options = options
        self.width = width
    }

    private var selectedOption: SKeyDropdownOption<Value>? {
        options.first { $0.value == selection }
    }

    public var body: some View {
        Menu {
            ForEach(options) { option in
                Button {
                    selection = option.value
                } label: {
                    if option.value == selection {
                        SKeyIconLabel(option.title, icon: "checkmark")
                    } else if let icon = option.icon {
                        SKeyIconLabel(option.title, icon: icon)
                    } else {
                        Text(option.title)
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                if let icon = selectedOption?.icon {
                    Image(skeyIcon: icon, size: 16)
                }

                Text(selectedOption?.selectedTitle ?? selectedOption?.title ?? String(describing: selection))
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: true, vertical: false)

                Spacer(minLength: 4)

                Image(skeyIcon: "chevron.up.chevron.down", size: 16)
                    .foregroundColor(.primary.opacity(0.75))
            }
            .padding(.horizontal, 12)
            .frame(minWidth: width, minHeight: 30, maxHeight: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isHovered ? Color(NSColor.controlBackgroundColor) : Color(NSColor.textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        isHovered ? Color.primary.opacity(0.32) : Color(NSColor.separatorColor),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color.black.opacity(0.05), radius: 1, x: 0, y: 0.5)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize(horizontal: true, vertical: true)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

public enum SKeyButtonVariant {
    case primary
    case secondary
    case destructive
}

public struct SKeyButtonStyle: ButtonStyle {
    public let variant: SKeyButtonVariant
    public var fullWidth: Bool
    private let isSquare: Bool

    public init(_ variant: SKeyButtonVariant = .secondary, fullWidth: Bool = false, isSquare: Bool = false) {
        self.variant = variant
        self.fullWidth = fullWidth
        self.isSquare = isSquare
    }

    public func makeBody(configuration: Configuration) -> some View {
        SKeyButtonBody(
            configuration: configuration,
            variant: variant,
            fullWidth: fullWidth,
            isSquare: isSquare
        )
    }
}

private struct SKeyButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let variant: SKeyButtonVariant
    let fullWidth: Bool
    let isSquare: Bool
    @State private var isHovered: Bool = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(foregroundColor)
            .padding(.horizontal, isSquare ? 0 : 12)
            .frame(maxWidth: fullWidth && !isSquare ? .infinity : nil)
            .frame(width: isSquare ? 30 : nil, height: 30)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(variant == .primary ? 0.08 : 0.04), radius: 1, x: 0, y: 0.5)
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1.0) : 0.45)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .onHover { hovering in
                isHovered = hovering
            }
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary:     return .white
        case .secondary:   return .primary
        case .destructive: return .red
        }
    }

    private var backgroundColor: Color {
        switch variant {
        case .primary:
            return isHovered ? SKeyTheme.accent.opacity(0.9) : SKeyTheme.accent
        case .secondary:
            return isHovered ? Color(NSColor.controlBackgroundColor) : Color(NSColor.textBackgroundColor)
        case .destructive:
            return isHovered ? Color.red.opacity(0.12) : Color(NSColor.textBackgroundColor)
        }
    }

    private var borderColor: Color {
        switch variant {
        case .primary:
            return SKeyTheme.accent.opacity(0.9)
        case .secondary:
            return isHovered ? Color.primary.opacity(0.32) : Color(NSColor.separatorColor)
        case .destructive:
            return Color.red.opacity(isHovered ? 0.5 : 0.35)
        }
    }
}

extension View {
    func skeySearchSurface(isFocused: Bool, usesGlass: Bool = true) -> some View {
        modifier(SKeySearchSurfaceModifier(isFocused: isFocused, usesGlass: usesGlass))
    }
}

private struct SKeySearchSurfaceModifier: ViewModifier {
    var isFocused: Bool
    var usesGlass: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Group {
            if usesGlass {
                content.skeyGlassSurface(in: shape, interactive: true)
            } else {
                content.background(SKeyTheme.inputBackground, in: shape)
            }
        }
        .overlay {
            shape.strokeBorder(isFocused ? SKeyTheme.accent : SKeyTheme.separator, lineWidth: 0.5)
                .allowsHitTesting(false)
        }
    }
}

public struct SKeyIconBadge: View {
    let symbol: String
    let color: Color
    let size: CGFloat
    let iconSize: CGFloat

    public init(_ symbol: String, color: Color, size: CGFloat = 28, iconSize: CGFloat = 16) {
        self.symbol = symbol
        self.color = color
        self.size = size
        self.iconSize = iconSize
    }

    public var body: some View {
        Image(skeyIcon: symbol, size: iconSize)
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
    }
}

// MARK: - Unified SKey Input Components

public struct SKeySearchField: View {
    public let placeholder: String
    @Binding public var text: String
    @FocusState private var isFocused: Bool

    public init(_ placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        self._text = text
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(skeyIcon: "magnifyingglass", size: 16)
                .foregroundColor(.secondary)

            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($isFocused)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(skeyIcon: "xmark.circle.fill", size: 16)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 32)
        .skeySearchSurface(isFocused: isFocused)
    }
}

public struct SKeyTextField: View {
    public let placeholder: String
    @Binding public var text: String
    public var leadingIcon: String?
    public var isMonospaced: Bool
    public var onSubmit: (() -> Void)?
    @FocusState private var isFocused: Bool

    public init(
        _ placeholder: String,
        text: Binding<String>,
        leadingIcon: String? = nil,
        isMonospaced: Bool = false,
        onSubmit: (() -> Void)? = nil
    ) {
        self.placeholder = placeholder
        self._text = text
        self.leadingIcon = leadingIcon
        self.isMonospaced = isMonospaced
        self.onSubmit = onSubmit
    }

    public var body: some View {
        HStack(spacing: 8) {
            if let leadingIcon {
                Image(skeyIcon: leadingIcon, size: 16)
                    .foregroundColor(.secondary)
            }

            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13, design: isMonospaced ? .monospaced : .default))
                .focused($isFocused)
                .onSubmit {
                    onSubmit?()
                }
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .skeyField(isFocused: isFocused)
    }
}

public struct SKeyMultilineTextField: View {
    let placeholder: String
    @Binding var text: String
    let focus: FocusState<Bool>.Binding

    public init(_ placeholder: String, text: Binding<String>, focus: FocusState<Bool>.Binding) {
        self.placeholder = placeholder
        self._text = text
        self.focus = focus
    }

    public var body: some View {
        ScrollView(.vertical) {
            TextField(placeholder, text: $text, axis: .vertical)
                .font(.system(size: 13))
                .lineSpacing(4)
                .textFieldStyle(.plain)
                .focused(focus)
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(minHeight: 76, maxHeight: 132)
        .padding(12)
        .skeyField(isFocused: focus.wrappedValue)
    }
}

public struct SKeySecureField: View {
    public let placeholder: String
    @Binding public var text: String
    public var leadingIcon: String?
    @State private var isRevealed: Bool = false
    @FocusState private var isFocused: Bool

    public init(
        _ placeholder: String,
        text: Binding<String>,
        leadingIcon: String? = "key"
    ) {
        self.placeholder = placeholder
        self._text = text
        self.leadingIcon = leadingIcon
    }

    public var body: some View {
        HStack(spacing: 8) {
            if let leadingIcon {
                Image(skeyIcon: leadingIcon, size: 16)
                    .foregroundColor(.secondary)
            }

            Group {
                if isRevealed {
                    TextField(placeholder, text: $text)
                } else {
                    SecureField(placeholder, text: $text)
                }
            }
            .textFieldStyle(.plain)
            .font(.system(size: 13, design: .monospaced))
            .focused($isFocused)

            if !text.isEmpty {
                Button {
                    isRevealed.toggle()
                } label: {
                    Image(skeyIcon: isRevealed ? "eye.slash" : "eye", size: 16)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .skeyField(isFocused: isFocused)
    }
}

// MARK: - Reusable KeyCap Badge (Flat Mechanical Style)

public struct KeyCapBadge: View {
    public let text: String
    public var isHighlighted: Bool = false

    public init(_ text: String, isHighlighted: Bool = false) {
        self.text = text
        self.isHighlighted = isHighlighted
    }

    public var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .monospacedDigit()
            .foregroundColor(isHighlighted ? SKeyTheme.accent : .primary)
            .frame(minWidth: text.count == 1 ? 20 : 24, minHeight: 20)
            .padding(.horizontal, text.count > 1 ? 8 : 4)

            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isHighlighted ? SKeyTheme.accent.opacity(0.1) : Color(NSColor.textBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(
                        isHighlighted ? SKeyTheme.accent.opacity(0.55) : Color(NSColor.separatorColor).opacity(0.75),
                        lineWidth: 0.5
                    )
            )
            .shadow(color: Color.black.opacity(0.06), radius: 1, x: 0, y: 0.5)
    }
}

// MARK: - SKey Official Logo View (Concept B Negative Space S)

public struct SKeyLogoView: View {
    public var size: CGFloat

    public init(size: CGFloat = 38) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            // Background Squircle
            RoundedRectangle(cornerRadius: size * 0.226, style: .continuous)
                .fill(Color(red: 8/255.0, green: 9/255.0, blue: 12/255.0))
                .frame(width: size, height: size)

            // Scaled Concept B Graphic
            GeometryReader { geo in
                let scale = geo.size.width / 512.0

                ZStack {
                    // Top Block (White)
                    Path { path in
                        path.move(to: CGPoint(x: 180 * scale, y: 136 * scale))
                        path.addLine(to: CGPoint(x: 332 * scale, y: 136 * scale))
                        path.addArc(
                            tangent1End: CGPoint(x: 360 * scale, y: 136 * scale),
                            tangent2End: CGPoint(x: 360 * scale, y: 164 * scale),
                            radius: 24 * scale
                        )
                        path.addLine(to: CGPoint(x: 360 * scale, y: 212 * scale))
                        path.addArc(
                            tangent1End: CGPoint(x: 360 * scale, y: 240 * scale),
                            tangent2End: CGPoint(x: 332 * scale, y: 240 * scale),
                            radius: 24 * scale
                        )
                        path.addLine(to: CGPoint(x: 236 * scale, y: 240 * scale))
                        path.addLine(to: CGPoint(x: 164 * scale, y: 168 * scale))
                        path.addArc(
                            tangent1End: CGPoint(x: 156 * scale, y: 160 * scale),
                            tangent2End: CGPoint(x: 180 * scale, y: 136 * scale),
                            radius: 18 * scale
                        )
                        path.closeSubpath()
                    }
                    .fill(Color.white)

                    // Bottom Block (Apple Electric Blue)
                    Path { path in
                        path.move(to: CGPoint(x: 332 * scale, y: 376 * scale))
                        path.addLine(to: CGPoint(x: 180 * scale, y: 376 * scale))
                        path.addArc(
                            tangent1End: CGPoint(x: 152 * scale, y: 376 * scale),
                            tangent2End: CGPoint(x: 152 * scale, y: 348 * scale),
                            radius: 24 * scale
                        )
                        path.addLine(to: CGPoint(x: 152 * scale, y: 300 * scale))
                        path.addArc(
                            tangent1End: CGPoint(x: 152 * scale, y: 272 * scale),
                            tangent2End: CGPoint(x: 180 * scale, y: 272 * scale),
                            radius: 24 * scale
                        )
                        path.addLine(to: CGPoint(x: 276 * scale, y: 272 * scale))
                        path.addLine(to: CGPoint(x: 348 * scale, y: 344 * scale))
                        path.addArc(
                            tangent1End: CGPoint(x: 356 * scale, y: 352 * scale),
                            tangent2End: CGPoint(x: 332 * scale, y: 376 * scale),
                            radius: 18 * scale
                        )
                        path.closeSubpath()
                    }
                    .fill(Color(red: 10/255.0, green: 132/255.0, blue: 255/255.0))
                }
            }
            .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.226, style: .continuous))
        .shadow(color: Color.black.opacity(0.2), radius: size * 0.08, x: 0, y: size * 0.04)
    }
}
