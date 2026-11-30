import AppKit
import SwiftUI

// MARK: - KeyboardCleanerView (Floating HUD)

public struct KeyboardCleanerView: View {
    @ObservedObject var controller: KeyboardCleanerController
    @ObservedObject var loc = LocalizationService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isCompact = false

    public init(controller: KeyboardCleanerController) {
        self.controller = controller
    }

    public var body: some View {
        SKeyGlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                // Drag Handle Indicator
                Image(skeyIcon: "line.3.horizontal", size: 16)
                    .foregroundColor(.secondary.opacity(0.6))
                    .padding(.leading, 4)
                    .help(L10n("cleaner.help.drag"))

                // Lock Status
                HStack(spacing: 4) {
                    SKeyIconBadge("lock.fill", color: SKeyTheme.accent, size: 24)

                    if !isCompact {
                        Text(L10n("cleaner.badge.locked"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(SKeyTheme.cardBackground, in: Capsule())

                // Esc Hold Indicator (Electric Blue accent, semantic green on unlock)
                let ringColor: Color = controller.unlockProgress >= 0.99 ? .green : SKeyTheme.accent
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.14), lineWidth: 2)
                            .frame(width: 24, height: 24)

                        Circle()
                            .trim(from: 0, to: controller.unlockProgress)
                            .stroke(ringColor, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .frame(width: 24, height: 24)
                            .rotationEffect(.degrees(-90))


                        Text("Esc")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(controller.isHoldingEsc ? ringColor : .primary)
                    }

                    Text(controller.isHoldingEsc ? L10n("cleaner.esc.holding") : L10n("cleaner.esc.hint"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(controller.isHoldingEsc ? ringColor : .primary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(SKeyTheme.cardBackground, in: Capsule())

                if !isCompact {
                    SKeyDropdown(
                        selection: Binding(
                            get: { controller.backgroundMode },
                            set: { mode in
                                withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion)) {
                                    controller.setBackgroundMode(mode)
                                }
                            }
                        ),
                        options: CleanerBackgroundMode.allCases.map {
                            SKeyDropdownOption($0, title: $0.title, icon: $0.icon)
                        }
                    )
                }

                // Primary Unlock Button
                Button {
                    controller.unlockAndClose()
                } label: {
                    HStack(spacing: 4) {
                        Image(skeyIcon: "lock.open.fill", size: 16)
                        Text(L10n("cleaner.button.unlock"))
                            .font(.system(size: 11, weight: .semibold))
                    }
                }
                .buttonStyle(SKeyButtonStyle(.primary))

                // Compact / Expand Toggle Button
                Button {
                    withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.16)) {
                        isCompact.toggle()
                    }
                } label: {
                    Image(skeyIcon: isCompact ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left", size: 16)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(SKeyButtonStyle(.secondary, isSquare: true))
                .help(isCompact ? L10n("cleaner.help.expand") : L10n("cleaner.help.collapse"))
                .accessibilityLabel(isCompact ? L10n("cleaner.help.expand") : L10n("cleaner.help.collapse"))
            }
            .padding(8)
            .skeyGlassSurface(in: Capsule())
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { _ in
                        controller.dragHUD()
                    }
            )
            .fixedSize()
        }
    }
}

// MARK: - VisualEffectBlurView Helper

public struct VisualEffectBlurView: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode

    public init(material: NSVisualEffectView.Material, blendingMode: NSVisualEffectView.BlendingMode) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
