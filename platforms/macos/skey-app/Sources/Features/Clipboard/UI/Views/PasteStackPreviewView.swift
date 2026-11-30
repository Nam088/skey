import AppKit
import SwiftUI

// MARK: - Paste Stack Preview

public struct PasteStackPreviewView: View {
    public let items: [ClipboardItem]

    public init(items: [ClipboardItem]) {
        self.items = items
    }

    public var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.element.id) { pair in
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(pair.offset + 1)")
                            .font(.system(size: 11, weight: .semibold))
                            .monospacedDigit()
                            .frame(minWidth: 16, alignment: .center)
                            .padding(4)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                            .foregroundStyle(Color.primary)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(pair.element.previewText)
                                .font(.system(size: 12))
                                .lineLimit(3)

                            Text(ByteCountFormatter.string(fromByteCount: Int64(pair.element.payloadSizeBytes), countStyle: .file))
                                .font(.system(size: 11))
                                .monospacedDigit()
                                .foregroundStyle(Color(nsColor: .tertiaryLabelColor))
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .skeyCard()
                }
            }
            .padding(.top, 4)
        }
    }
}
