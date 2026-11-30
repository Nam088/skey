import SwiftUI

// MARK: - Collapsed Paste Stack

public struct PasteStackCollapsedView: View {
    public let stackItems: [ClipboardItem]
    public let totalCount: Int
    public let isSelected: Bool
    public let onSelect: () -> Void
    public let onCancel: () -> Void

    public init(
        stackItems: [ClipboardItem],
        totalCount: Int,
        isSelected: Bool,
        onSelect: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.stackItems = stackItems
        self.totalCount = totalCount
        self.isSelected = isSelected
        self.onSelect = onSelect
        self.onCancel = onCancel
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: ClipboardPopupUI.cornerRadius, style: .continuous)

        HStack(spacing: 8) {
            Button(action: onSelect) {
                HStack(spacing: 8) {
                    Image(skeyIcon: "square.stack.3d.up", size: 16)
                        .foregroundStyle(SKeyTheme.accent)

                    Text(L10n(.clipboardPasteStackTitle))
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .layoutPriority(1)

                    if let firstItem = stackItems.first {
                        Text(firstItem.previewText)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Text(totalCount, format: .number)
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                }
                .frame(height: ClipboardPopupUI.itemHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            Button(action: onCancel) {
                Image(skeyIcon: "xmark.circle.fill", size: 16)
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(L10n(.clipboardPasteStackRemove))
            .accessibilityLabel(L10n(.clipboardPasteStackRemove))
        }
        .padding(.horizontal, 8)
        .background(isSelected ? SKeyTheme.accent.opacity(0.10) : SKeyTheme.cardBackground, in: shape)
        .overlay {
            shape.strokeBorder(isSelected ? SKeyTheme.accent.opacity(0.40) : SKeyTheme.separator, lineWidth: 1)
                .allowsHitTesting(false)
        }
    }
}
