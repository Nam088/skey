import AppKit
import SwiftUI

// MARK: - Native Focused Search Field

public struct NativeSearchField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var onSubmit: () -> Void
    var onFocusChanged: (Bool) -> Void

    public init(text: Binding<String>, placeholder: String = "Search clipboard history...", onSubmit: @escaping () -> Void, onFocusChanged: @escaping (Bool) -> Void = { _ in }) {
        self._text = text
        self.placeholder = placeholder
        self.onSubmit = onSubmit
        self.onFocusChanged = onFocusChanged
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public func makeNSView(context: Context) -> FocusSearchTextField {
        let textField = FocusSearchTextField()
        textField.placeholderString = placeholder
        textField.stringValue = text
        textField.isBordered = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.font = .systemFont(ofSize: 13, weight: .regular)
        textField.textColor = .labelColor
        textField.delegate = context.coordinator
        textField.cell?.wraps = false
        textField.cell?.isScrollable = true
        return textField
    }

    public func updateNSView(_ nsView: FocusSearchTextField, context: Context) {
        context.coordinator.parent = self
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
    }

    public final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: NativeSearchField

        init(_ parent: NativeSearchField) {
            self.parent = parent
        }

        public func controlTextDidBeginEditing(_ notification: Notification) {
            parent.onFocusChanged(true)
        }

        public func controlTextDidEndEditing(_ notification: Notification) {
            parent.onFocusChanged(false)
        }

        public func controlTextDidChange(_ obj: Notification) {
            guard let textField = obj.object as? NSTextField else { return }
            parent.text = textField.stringValue
        }

        public func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit()
                return true
            }
            return false
        }
    }
}

public final class FocusSearchTextField: NSTextField {
    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.window else { return }
            window.makeFirstResponder(self)
        }
    }
}

// MARK: - Search Field View Container

public struct SearchFieldView: View {
    @Binding var query: String
    let submitAction: () -> Void
    @State private var isFocused = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(query: Binding<String>, submitAction: @escaping () -> Void) {
        self._query = query
        self.submitAction = submitAction
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(skeyIcon: "magnifyingglass", size: 16)
                .foregroundStyle(SKeyTheme.accent)

            NativeSearchField(
                text: $query,
                placeholder: L10n(.clipboardSearchPlaceholder),
                onSubmit: submitAction,
                onFocusChanged: { isFocused = $0 }
            )
            .frame(height: 20)

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(skeyIcon: "xmark.circle.fill", size: 16)
                        .foregroundStyle(Color.secondary.opacity(0.75))
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 32)
        .skeySearchSurface(isFocused: isFocused, usesGlass: false)
        .animation(SKeyTheme.motion(reduceMotion: reduceMotion, duration: 0.14), value: query.isEmpty)
    }
}
