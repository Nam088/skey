import AppKit
import SwiftUI

// MARK: - List Item Row (Maccy-Style High Performance Item)

public struct ClipboardListItemView: View, Equatable {
    public let item: ClipboardItem
    public let index: Int
    public let isSelected: Bool
    public let selectionAppearance: SelectionAppearance
    public let attributedTitle: AttributedString
    public let appIcon: NSImage?
    public let thumbnail: NSImage?
    public let colorSwatchImage: NSImage?
    public let stackPosition: Int?
    public let showApplicationIcons: Bool
    public var imageThumbnailHeight: CGFloat = 40

    public let onHoverSelect: (UUID, Bool) -> Void
    public let onToggleStack: () -> Void
    public let onTogglePin: () -> Void
    public let onDelete: () -> Void
    public let onTap: () -> Void
    public let thumbnailLoader: () async -> NSImage?

    @State private var loadedThumbnail: NSImage?
    @State private var isHovered = false

    public static func == (lhs: ClipboardListItemView, rhs: ClipboardListItemView) -> Bool {
        // Only compare identity and dynamic state - exclude cached/computed properties
        // This allows SwiftUI to skip re-renders when only cache-dependent props change
        lhs.item.id == rhs.item.id &&
        lhs.isSelected == rhs.isSelected &&
        lhs.index == rhs.index &&
        lhs.selectionAppearance == rhs.selectionAppearance &&
        lhs.stackPosition == rhs.stackPosition &&
        lhs.showApplicationIcons == rhs.showApplicationIcons &&
        lhs.imageThumbnailHeight == rhs.imageThumbnailHeight
    }

    public var body: some View {
        let selectionShape = selectionAppearance.shape(cornerRadius: ClipboardPopupUI.cornerRadius)
        let stackBorder = !isSelected && stackPosition != nil ? Color.primary.opacity(0.10) : .clear

        return HStack(spacing: 8) {
            // Leading: App Icon
            if showApplicationIcons, let appIcon {
                Image(nsImage: appIcon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 16, height: 16)
                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                    .padding(.leading, 8)
            } else {
                Spacer()
                    .frame(width: 6)
            }

            // Main Content: either large image thumbnail or leading accessory + title
            mainContentView

            Spacer(minLength: 4)

            // Trailing Accessories (Copy count, Pin badge, Hover actions, Shortcut)
            trailingAccessoriesView
        }
        .frame(minHeight: item.contentType == .image ? max(56, imageThumbnailHeight + 8) : ClipboardPopupUI.itemHeight)
        .padding(.vertical, item.contentType == .image ? 4 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(isSelected ? Color.white : Color.primary)
        .background(rowBackground)
        .clipShape(selectionShape)
        .overlay {
            selectionShape.stroke(stackBorder, lineWidth: 0.5)
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
            onHoverSelect(item.id, hovering)
        }
        .onTapGesture(perform: onTap)
        .task(id: item.id) {
            if item.contentType == .image && thumbnail == nil && loadedThumbnail == nil {
                loadedThumbnail = await thumbnailLoader()
            }
        }
    }

    // MARK: - Main Content View

    @ViewBuilder
    private var mainContentView: some View {
        if item.contentType == .image {
            if let imageToDisplay = (thumbnail ?? loadedThumbnail) {
                Image(nsImage: imageToDisplay)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: max(50, imageThumbnailHeight))
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(isSelected ? Color.white.opacity(0.4) : Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 0.75)
                    )
                    .shadow(color: Color.black.opacity(0.06), radius: 1.5, x: 0, y: 1)
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.mini)
                    Text(attributedTitle)
                        .font(.system(size: 12))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Color.secondary)
                }
            }
        } else {
            HStack(spacing: 8) {
                leadingAccessoryView

                if AppSettings.shared.clipboard.showInvisibleCharacters {
                    Text(ClipboardStore.formatInvisibleCharacters(item.textContent ?? item.previewText))
                        .font(.system(size: 13))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.trailing, 4)
                } else {
                    Text(attributedTitle)
                        .font(.system(size: 13))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.trailing, 4)
                }
            }
        }
    }

    // MARK: - Leading Accessory

    @ViewBuilder
    private var leadingAccessoryView: some View {
        if let colorSwatchImage {
            Image(nsImage: colorSwatchImage)
                .resizable()
                .frame(width: 12, height: 12)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.primary.opacity(0.15), lineWidth: 1))
        } else if item.contentType == .fileReference {
            Image(skeyIcon: "doc.fill", size: 16)
                .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Color.secondary)
        } else if isLink(item.textContent) {
            Image(skeyIcon: "link", size: 16)
                .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Color.accentColor)
        }
    }

    private var rowBackground: Color {
        if isSelected { return SKeyTheme.accent }
        if stackPosition != nil { return Color.primary.opacity(0.045) }
        return isHovered ? Color(nsColor: .quaternaryLabelColor).opacity(0.4) : Color.white.opacity(0.001)
    }

    // MARK: - Trailing Accessories

    @ViewBuilder
    private var trailingAccessoriesView: some View {
        HStack(spacing: 4) {
            // Multi-item Paste Stack position badge
            if let stackPosition {
                Text("\(stackPosition)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .frame(minWidth: 18, minHeight: 18)
                    .padding(.horizontal, 4)
                    .background(
                        isSelected ? Color.white.opacity(0.28) : Color.primary.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                    )
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
            }

            // Copy Count Badge
            if item.copyCount > 1 {
                Text("×\(item.copyCount)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
            }

            // Quick Multi-Select / Pin / Delete Action Buttons
            if isHovered {
                HStack(spacing: 4) {
                    Button(action: onToggleStack) {
                        Image(skeyIcon: stackPosition != nil ? "checkmark.circle.fill" : "checkmark.circle", size: 16)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(
                                isSelected
                                    ? Color.white
                                    : (stackPosition != nil ? SKeyTheme.accent : Color.primary.opacity(0.75))
                            )
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)

                    Button(action: onTogglePin) {
                        Image(skeyIcon: item.isPinned ? "pin.fill" : "pin", size: 16)
                            .foregroundStyle(item.isPinned ? (isSelected ? Color.white : SKeyTheme.accent) : (isSelected ? Color.white : Color.primary.opacity(0.75)))
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)

                    Button(action: onDelete) {
                        Image(skeyIcon: "trash", size: 16)
                            .foregroundStyle(isSelected ? Color.white : Color.red.opacity(0.85))
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                }
                .transition(.opacity)
            } else if item.isPinned {
                Image(skeyIcon: "pin.fill", size: 16)
                    .foregroundStyle(isSelected ? Color.white : SKeyTheme.accent)
            }

            // Number Shortcut Badge (⌘1 ... ⌘9)
            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary.opacity(0.7))
            }
        }
        .padding(.trailing, 8)
    }

    private func isLink(_ text: String?) -> Bool {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines),
              text.hasPrefix("http://") || text.hasPrefix("https://") else { return false }
        return true
    }
}
