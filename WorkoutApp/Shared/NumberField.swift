import SwiftUI

/// A numeric field that reports every keystroke, so nothing is lost if the user
/// taps elsewhere before "committing" the value.
struct NumberField: View {
    let placeholder: String
    let value: Double?
    var allowsDecimal = true
    let onChange: (Double?) -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(allowsDecimal ? .decimalPad : .numberPad)
            .focused($isFocused)
            .multilineTextAlignment(.center)
            .textFieldStyle(.roundedBorder)
            .onAppear { text = value?.trimmedText ?? "" }
            .onChange(of: value) { _, newValue in
                // Leave the text alone while typing so "2." is not rewritten to "2".
                if !isFocused { text = newValue?.trimmedText ?? "" }
            }
            .onChange(of: text) { _, newText in
                let parsed = Self.parse(newText)
                if parsed != value { onChange(parsed) }
            }
    }

    private static func parse(_ text: String) -> Double? {
        guard let number = Double(text.replacingOccurrences(of: ",", with: ".")),
              number.isFinite, number >= 0, number < 100_000
        else { return nil }
        return number
    }
}

/// Closes whichever keyboard is open.
@MainActor
func dismissKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

extension View {
    /// Shows a Done button right above the keyboard for as long as it is open. The number pads have
    /// no Return key, so tapping a box by accident would otherwise leave the keyboard covering the
    /// sets. This listens for the keyboard itself instead of relying on the toolbar's keyboard
    /// placement, which SwiftUI can leave out.
    func keyboardDoneBar() -> some View {
        modifier(KeyboardDoneBar())
    }
}

private struct KeyboardDoneBar: ViewModifier {
    @State private var isKeyboardShowing = false

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if isKeyboardShowing {
                    HStack {
                        Spacer()
                        Button("Done", systemImage: "keyboard.chevron.compact.down") { dismissKeyboard() }
                            .buttonStyle(.borderedProminent)
                            .accessibilityLabel("Hide keyboard")
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 6)
                    .background(.bar)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                isKeyboardShowing = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                isKeyboardShowing = false
            }
    }
}
