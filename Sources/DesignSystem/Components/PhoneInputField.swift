import SwiftUI

public struct PhoneInputField: View {
    public let title: String?
    public let errorMessage: String?
    @Binding public var phone: String
    @Binding public var isValid: Bool

    @State private var selectedCountry: CountryPhoneCode = .belarus
    @State private var formattedInput: String = ""
    @State private var inputError: String?
    @FocusState private var isFocused: Bool

    public init(
        title: String? = "НОМЕР ТЕЛЕФОНА",
        errorMessage: String? = nil,
        phone: Binding<String>,
        isValid: Binding<Bool> = .constant(false)
    ) {
        self.title = title
        self.errorMessage = errorMessage
        self._phone = phone
        self._isValid = isValid
    }

    private var hasError: Bool {
        guard let errorMessage = inputError ?? errorMessage else { return false }
        return !errorMessage.isEmpty
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title, !title.isEmpty {
                Text(title)
                    .font(.yarBodyXSMedium)
                    .foregroundColor(hasError ? .yarError : .yarSubject40)
                    .accessibilityHidden(true)
            }

            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                // Country Code Picker Menu
                countryPickerMenu.frame(minHeight: 44)

                // Phone Number Digits Input Field
                ZStack(alignment: .leading) {
                    if formattedInput.isEmpty {
                        Text(selectedCountry.placeholderMask)
                            .font(.yarBodySRegular)
                            .foregroundColor(.yarSubject50)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }

                    TextField("", text: Binding(
                        get: { formattedInput },
                        set: { handleInputChanged($0) }
                    ))
                    .focused($isFocused)
                    .font(.yarBodySRegular)
                    .foregroundColor(.yarSubject00)
                    .tint(.yarSecondary)
                    .keyboardType(.numberPad)
                    .textContentType(.telephoneNumber)
                    .frame(minHeight: 44)
                    .accessibilityLabel(title ?? "Номер телефона")
                }
            }
            .yarInputSurface(focused: isFocused, invalid: hasError)

            // Error display
            if let errorMessage = inputError ?? errorMessage, !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.yarBodyXSRegular)
                    .foregroundColor(.yarError)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .onAppear {
            if formattedInput.isEmpty && !phone.isEmpty { handleInputChanged(phone) }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if isFocused {
                    Spacer()
                    Button("Готово") { isFocused = false }
                        .accessibilityLabel("Скрыть клавиатуру")
                        .accessibilityIdentifier("phoneInput.dismissKeyboard")
                }
            }
        }
    }

    private var countryPickerMenu: some View {
        Menu {
            ForEach(CountryPhoneCode.allCases) { country in
                Button(action: {
                    selectCountry(country)
                }) {
                    Text("\(country.flag) \(country.countryName) (\(country.dialCode))")
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(selectedCountry.flag)
                    .font(.system(size: 20))
                Text(selectedCountry.dialCode)
                    .font(.yarBodySRegular)
                    .foregroundColor(.yarSubject00)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.yarSubject40)
            }
            .padding(.trailing, 6)
        }
    }

    private func selectCountry(_ country: CountryPhoneCode) {
        guard country != selectedCountry else { return }
        selectedCountry = country
        apply(formattedInput, localOnly: true)
    }

    private func handleInputChanged(_ newValue: String) {
        apply(newValue, localOnly: false)
    }

    private func apply(_ value: String, localOnly: Bool) {
        let entry = PhoneEntry(value, country: selectedCountry, localOnly: localOnly)
        selectedCountry = entry.country
        isValid = entry.isValid
        if entry.unsupported || entry.digits.count > entry.country.maxDigits {
            formattedInput = value
            phone = value
            inputError = "Проверьте код страны и количество цифр."
            return
        }
        inputError = nil
        phone = entry.international
        formattedInput = entry.country == .belarus
            ? Self.formatBelarusNumber(entry.digits)
            : Self.formatRussiaNumber(entry.digits)
    }

    public static func formatBelarusNumber(_ rawDigits: String) -> String {
        let digits = String(rawDigits.filter { $0.isNumber }.prefix(9))
        var result = ""
        for (index, char) in digits.enumerated() {
            if index == 2 {
                result.append(" ")
            } else if index == 5 || index == 7 {
                result.append("-")
            }
            result.append(char)
        }
        return result
    }

    public static func formatRussiaNumber(_ rawDigits: String) -> String {
        let digits = String(rawDigits.filter { $0.isNumber }.prefix(10))
        var result = ""
        for (index, char) in digits.enumerated() {
            if index == 3 {
                result.append(" ")
            } else if index == 6 || index == 8 {
                result.append("-")
            }
            result.append(char)
        }
        return result
    }
}

#Preview {
    ZStack {
        Color.yarSubject95.ignoresSafeArea()
        VStack(spacing: 24) {
            PhoneInputField(
                phone: .constant("+375291234567"),
                isValid: .constant(true)
            )
            PhoneInputField(
                phone: .constant(""),
                isValid: .constant(false)
            )
        }
        .padding()
    }
}
