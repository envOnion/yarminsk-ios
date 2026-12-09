import Foundation

public enum ValidationRules {
    private static let emailRegex = try? NSRegularExpression(
        pattern: #"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,64}$"#,
        options: .caseInsensitive
    )

    private static let belPhoneRegex = try? NSRegularExpression(pattern: #"^\d{9}$"#)
    private static let rusPhoneRegex = try? NSRegularExpression(pattern: #"^\d{10}$"#)

    public static func isValidEmail(_ email: String) -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let regex = emailRegex else { return !trimmed.isEmpty }
        let range = NSRange(location: 0, length: trimmed.utf16.count)
        return regex.firstMatch(in: trimmed, options: [], range: range) != nil
    }

    public static func isValidPassword(_ password: String) -> Bool {
        return password.count >= 6
    }

    public static func isValidBelarusPhone(_ phoneDigits: String) -> Bool {
        guard let regex = belPhoneRegex else { return phoneDigits.count == 9 }
        let range = NSRange(location: 0, length: phoneDigits.utf16.count)
        return regex.firstMatch(in: phoneDigits, options: [], range: range) != nil
    }

    public static func isValidRussiaPhone(_ phoneDigits: String) -> Bool {
        guard let regex = rusPhoneRegex else { return phoneDigits.count == 10 }
        let range = NSRange(location: 0, length: phoneDigits.utf16.count)
        return regex.firstMatch(in: phoneDigits, options: [], range: range) != nil
    }
}

public enum CountryPhoneCode: String, CaseIterable, Identifiable, Sendable {
    case belarus = "+375"
    case russia = "+7"

    public var id: String { rawValue }

    public var dialCode: String { rawValue }

    public var flag: String {
        switch self {
        case .belarus: return "🇧🇾"
        case .russia: return "🇷🇺"
        }
    }

    public var countryName: String {
        switch self {
        case .belarus: return "Беларусь"
        case .russia: return "Россия"
        }
    }

    public var maxDigits: Int {
        switch self {
        case .belarus: return 9
        case .russia: return 10
        }
    }

    public var placeholderMask: String {
        switch self {
        case .belarus: return "XX XXX-XX-XX"
        case .russia: return "XXX XXX-XX-XX"
        }
    }
}

/// Normalize complete numbers while allowing a local number to be edited digit by digit.
/// Keep invalid input visible so the guest can correct it without losing digits.
struct PhoneEntry {
    let country: CountryPhoneCode
    let digits: String
    let unsupported: Bool

    init(_ input: String, country selected: CountryPhoneCode, localOnly: Bool = false) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let explicit = text.hasPrefix("+")
        let body = explicit ? text.dropFirst() : text[...]
        var number = String(body.filter { $0.isASCII && $0.isNumber })
        var region = selected
        var invalid = body.contains { !($0.isASCII && $0.isNumber) && !$0.isWhitespace && !"()-–—".contains($0) }
        if !localOnly && !invalid {
            if explicit {
                if number.hasPrefix("375") {
                    region = .belarus
                    number.removeFirst(3)
                } else if number.hasPrefix("7") {
                    region = .russia
                    number.removeFirst()
                } else {
                    invalid = true
                }
            } else if number.hasPrefix("80") && number.count == 11 {
                region = .belarus
                number.removeFirst(2)
            } else if selected == .belarus && number.hasPrefix("375") && number.count == 12 {
                number.removeFirst(3)
            } else if selected == .russia && number.count == 11 && (number.hasPrefix("8") || number.hasPrefix("7")) {
                number.removeFirst()
            }
        }
        country = region
        digits = number
        unsupported = invalid
    }

    var isValid: Bool {
        guard !unsupported else { return false }
        switch country {
        case .belarus: return !digits.hasPrefix("80") && ValidationRules.isValidBelarusPhone(digits)
        case .russia: return ValidationRules.isValidRussiaPhone(digits)
        }
    }

    var international: String {
        guard !unsupported, !digits.isEmpty else { return "" }
        return country.dialCode + digits
    }
}
