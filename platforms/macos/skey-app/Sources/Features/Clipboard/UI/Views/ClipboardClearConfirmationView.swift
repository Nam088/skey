import AppKit
import SwiftUI

// MARK: - In-Panel Clear Confirmation Dialog View

public struct ClipboardClearConfirmationView: View {
    @ObservedObject public var viewModel: ClipboardHistoryViewModel
    public let isClearAll: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(viewModel: ClipboardHistoryViewModel, isClearAll: Bool) {
        self.viewModel = viewModel
        self.isClearAll = isClearAll
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.3)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .onTapGesture {
                    withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.15)) {
                        viewModel.showClearConfirmation = false
                        viewModel.showClearAllConfirmation = false
                    }
                }

            VStack(spacing: 12) {
                SKeyIconBadge("trash", color: .red.opacity(0.85), size: 40, iconSize: 22)

                Text(isClearAll ? L10n(.clipboardClearAllConfirmMessage) : L10n(.clipboardClearConfirmMessage))
                    .font(.system(size: 13, weight: .medium))
                    .multilineTextAlignment(.center)
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)

                Toggle(isOn: Binding(
                    get: { viewModel.settings.suppressClearAlert },
                    set: { viewModel.settings.suppressClearAlert = $0 }
                )) {
                    Text(L10n(.clipboardClearDontAskAgain))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .toggleStyle(.checkbox)

                HStack(spacing: 12) {
                    Button(action: {
                        withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.15)) {
                            viewModel.showClearConfirmation = false
                            viewModel.showClearAllConfirmation = false
                        }
                    }) {
                        Text(L10n(.clipboardCancel))
                            .font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SKeyButtonStyle(.secondary, fullWidth: true))

                    Button(action: {
                        withAnimation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.15)) {
                            viewModel.showClearConfirmation = false
                            viewModel.showClearAllConfirmation = false
                        }
                        Task {
                            if isClearAll {
                                await viewModel.clearAll()
                            } else {
                                await viewModel.clearUnpinned()
                            }
                        }
                    }) {
                        Text(isClearAll ? L10n(.clipboardClearAllConfirm) : L10n(.clipboardClearConfirm))
                            .font(.system(size: 12, weight: .semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SKeyButtonStyle(.destructive, fullWidth: true))
                }
            }
            .padding(16)
            .frame(width: 250)
            .skeyCard()
            .shadow(color: .black.opacity(0.3), radius: 12, x: 0, y: 4)
        }
        .transition(.opacity)
    }
}
