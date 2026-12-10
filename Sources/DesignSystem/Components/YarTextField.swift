import SwiftUI

public struct YarTextField: View {
    public let placeholder: String
    public let title: String?
    @Binding public var text: String
    public let isSecure: Bool
    public let errorMessage: String?
    public let keyboardType: UIKeyboardType
    public let textContentType: UITextContentType?
    public let autocapitalization: TextInputAutocapitalization
    public let autocorrectionDisabled: Bool

    @State private var isPasswordVisible: Bool = false
    @FocusState private var isFocused: Bool

    public init(
        placeholder: String,
        title: String? = nil,
        text: Binding<String>,
        isSecure: Bool = false,
        errorMessage: String? = nil,
        keyboardType: UIKeyboardType = .default,
        textContentType: UITextContentType? = nil,
        autocapitalization: TextInputAutocapitalization = .never,
        autocorrectionDisabled: Bool = true
    ) {
        self.placeholder = placeholder
        self.title = title
        self._text = text
        self.isSecure = isSecure
        self.errorMessage = errorMessage
        self.keyboardType = keyboardType
        self.textContentType = textContentType
        self.autocapitalization = autocapitalization
        self.autocorrectionDisabled = autocorrectionDisabled
    }

    private var hasError: Bool {
        guard let errorMessage else { return false }
        return !errorMessage.isEmpty
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title, !title.isEmpty {
                Text(title)
                    .font(.yarBodyXSMedium)
                    .foregroundColor(hasError ? .yarError : .yarSubject40)
                    .accessibilityHidden(true)
            }

            HStack(spacing: 8) {
                inputFieldView

                if isSecure {
                    Button(action: {
                        isPasswordVisible.toggle()
                    }) {
                        Image(systemName: isPasswordVisible ? "eye.slash" : "eye")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.yarSubject40)
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isPasswordVisible ? "Скрыть пароль" : "Показать пароль")
                }
            }
            .yarInputSurface(focused: isFocused, invalid: hasError)

            // Validation error message
            if let errorMessage, !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.yarBodyXSRegular)
                    .foregroundColor(.yarError)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if isFocused {
                    Spacer()
                    Button("Готово") { isFocused = false }
                        .accessibilityLabel("Скрыть клавиатуру")
                        .accessibilityIdentifier("textInput.dismissKeyboard")
                }
            }
        }
    }

    @ViewBuilder
    private var inputFieldView: some View {
        ZStack(alignment: .leading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(.yarBodySRegular)
                    .foregroundColor(.yarSubject50)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }

            if isSecure && !isPasswordVisible {
                SecureField("", text: $text)
                    .focused($isFocused)
                    .frame(minHeight: 44)
                    .font(.yarBodySRegular)
                    .foregroundColor(.yarSubject00)
                    .tint(.yarSecondary)
                    .textContentType(textContentType)
            } else {
                TextField("", text: $text)
                    .focused($isFocused)
                    .frame(minHeight: 44)
                    .font(.yarBodySRegular)
                    .foregroundColor(.yarSubject00)
                    .tint(.yarSecondary)
                    .keyboardType(keyboardType)
                    .textContentType(textContentType)
                    .textInputAutocapitalization(autocapitalization)
                    .autocorrectionDisabled(autocorrectionDisabled)
            }
        }
        .accessibilityLabel(title ?? placeholder)
        .submitLabel(.done)
        .onSubmit { isFocused = false }
    }
}

#Preview {
    ZStack {
        Color.yarSubject95.ignoresSafeArea()
        VStack(spacing: 24) {
            YarTextField(
                placeholder: "Email",
                title: "Электронная почта",
                text: .constant("test@example.com")
            )
            YarTextField(
                placeholder: "Пароль",
                title: "Пароль",
                text: .constant("123456"),
                isSecure: true
            )
            YarTextField(
                placeholder: "Пароль с ошибкой",
                text: .constant("123"),
                isSecure: true,
                errorMessage: "Минимум 6 символов"
            )
        }
        .padding()
    }
}
