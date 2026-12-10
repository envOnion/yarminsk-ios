import Foundation

public enum VenueDetails {
    public static let city = "Минск"
    public static let street = "Володарского, 18"
    public static let hours = "Бар открыт 24/7"
    public static let address = city + ", ул. " + street
    public static let phone = "+375 29 145-55-31"
    public static let phoneURL = URL(string: "tel:+375291455531")!
    // Building coordinates verified against the address in Yandex Maps.
    public static let mapURL = URL(string: "https://yandex.ru/map-widget/v1/?ll=27.552560%2C53.896262&pt=27.552560%2C53.896262%2Cpm2gnm&z=17&l=map&lang=ru_RU")!
    public static let routeURL = URL(string: "https://yandex.ru/maps/?rtext=~53.896262%2C27.552560&rtt=pd&z=17")!
    public static let mapTermsURL = URL(string: "https://yandex.ru/legal/maps_termsofuse/")!
    public static let mapReferer = "http://6821147058.ymapapp"
}

public enum MenuService: String, Decodable, CaseIterable {
    case main, breakfast, lunch

    public var title: String {
        switch self {
        case .main: return "Основное"
        case .breakfast: return "Завтраки"
        case .lunch: return "Обеды"
        }
    }
}

public struct VenueMenu: Decodable {
    public let updatedAt: String
    public let currency: String
    public let categories: [MenuCategory]

    public static func load() throws -> VenueMenu {
        try decode(BundledContent.data("menu"))
    }

    static func decode(_ data: Data) throws -> VenueMenu {
        let menu = try JSONDecoder().decode(Self.self, from: data)
        let date = DateFormatter()
        date.locale = Locale(identifier: "en_US_POSIX")
        date.dateFormat = "yyyy-MM-dd"
        guard menu.currency == "BYN", let day = date.date(from: menu.updatedAt),
              date.string(from: day) == menu.updatedAt,
              Set(menu.categories.map(\.service)) == Set(MenuService.allCases) else { throw InvalidCatalog() }
        var ids = Set<String>()
        func unique(_ id: String) -> Bool { !id.isBlank && ids.insert(id).inserted }
        for group in menu.categories {
            guard unique(group.id), !group.title.isBlank, !group.items.isEmpty else { throw InvalidCatalog() }
            var names = Set<String>()
            for item in group.items {
                guard unique(item.id), !item.name.isBlank, names.insert(item.name.searchKey).inserted,
                      !item.variants.isEmpty else { throw InvalidCatalog() }
                var sizes = Set<String>()
                for variant in item.variants {
                    guard unique(variant.id), variant.id.hasPrefix(item.id + "/"),
                          sizes.insert(variant.size).inserted,
                          item.variants.count == 1 || !variant.size.isBlank,
                          (1...99_999_999).contains(variant.priceKopecks) else { throw InvalidCatalog() }
                }
            }
        }
        return menu
    }

    private struct InvalidCatalog: Error {}

    public var displayDate: String { updatedAt.split(separator: "-").reversed().joined(separator: ".") }

    // Browsing uses a service. Typing searches every service unless a category was explicitly chosen.
    public func filtered(query: String, categoryID: String?, browsing service: MenuService? = nil) -> [MenuCategory] {
        let search = MenuSearch(query)
        if search.isEmpty && !query.isBlank { return [] }
        let groups: [MenuCategory] = categories.compactMap { category in
            if let categoryID {
                guard category.id == categoryID else { return nil }
            } else if search.isEmpty, let service, category.service != service {
                return nil
            }
            guard !search.isEmpty else { return category }
            let matches = category.items.filter { item in
                guard search.matchesSize(of: item) else { return false }
                let text = [item.name, item.description, item.details, category.title, category.service.title]
                    .joined(separator: " ").searchKey
                let words = Set(text.split(separator: " ").map(String.init))
                return search.words.allSatisfy { term in
                    text.contains(term) || Self.ingredientForms[term].map { !$0.isDisjoint(with: words) } == true
                }
            }
            guard !matches.isEmpty else { return nil }
            let items = matches.sorted { search.nameMatch($0) && !search.nameMatch($1) }
            return MenuCategory(id: category.id, service: category.service, title: category.title,
                                note: category.note, items: items)
        }
        guard !search.words.isEmpty else { return groups }
        return groups.sorted { search.nameMatch($0.items[0]) && !search.nameMatch($1.items[0]) }
    }

    // Expand only known nouns. Removing endings from every word would also change dish names.
    private static let ingredientForms: [String: Set<String>] = {
        let groups = [
            "креветка креветки креветку креветкой креветок креветками",
            "гриб грибы гриба грибов грибом грибами",
            "яйцо яйца яиц яйцом яйцами",
            "щека щеки щеку щек щекой щеками щечка щечки щечек щечками",
            "огурец огурцы огурца огурцов огурцом огурцами",
            "курица курицы курицу курицей куриное куриный куриная куриные куриного куриным",
            "говядина говядины говядину говядиной говяжий говяжья говяжье говяжьи говяжьей говяжьим",
            "картофель картофеля картофелем картофельное картофельным",
            "клубника клубники клубнику клубникой",
            "мята мяты мяту мятой",
            "шоколад шоколада шоколадом",
            "томат томаты томата томатов томатом томатами помидор помидоры помидора помидоров помидором помидорами",
            "орех орехи ореха орехов орехом орехами"
        ]
        var index: [String: Set<String>] = [:]
        for group in groups {
            let forms = Set(group.split(separator: " ").map(String.init))
            for form in forms { index[form] = forms }
        }
        return index
    }()
}

/// Match measurements as whole values. A query for 1 л must not match 0,1 л.
private struct MenuSearch {
    let words: [String]
    private let sizes: Set<String>
    var isEmpty: Bool { words.isEmpty && sizes.isEmpty }

    init(_ query: String) {
        let parsed = Self.split(query)
        sizes = parsed.sizes
        words = parsed.text.searchKey.split(separator: " ").map(String.init)
    }

    func nameMatch(_ item: MenuItem) -> Bool {
        guard !words.isEmpty else { return false }
        let name = item.name.searchKey
        return words.allSatisfy { name.contains($0) }
    }

    func matchesSize(of item: MenuItem) -> Bool {
        sizes.isEmpty || item.variants.contains { sizes.isSubset(of: Self.split($0.size).sizes) }
    }

    private static let measurement = try! NSRegularExpression(
        pattern: #"(?<![\p{L}\d])(\d+(?:[.,]\d+)?)\s*(мл|л|г)(?![\p{L}\d])"#
    )

    private static func split(_ input: String) -> (text: String, sizes: Set<String>) {
        let text = input.lowercased() as NSString
        let matches = measurement.matches(in: text as String, range: NSRange(location: 0, length: text.length))
        var sizes = Set<String>()
        let remainder = NSMutableString(string: text as String)
        for match in matches.reversed() {
            let raw = text.substring(with: match.range(at: 1)).replacingOccurrences(of: ",", with: ".")
            let unit = text.substring(with: match.range(at: 2))
            guard let value = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")) else { continue }
            let amount = unit == "л" ? value * 1000 : value
            sizes.insert(NSDecimalNumber(decimal: amount).stringValue + (unit == "г" ? "г" : "мл"))
            remainder.replaceCharacters(in: match.range, with: " ")
        }
        return (remainder as String, sizes)
    }
}

private extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var searchKey: String {
        lowercased().replacingOccurrences(of: "ё", with: "е")
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ")
    }
}

public struct MenuCategory: Decodable, Identifiable {
    public let id: String
    public let service: MenuService
    public let title: String
    public let note: String?
    public let items: [MenuItem]
}

public struct MenuItem: Decodable, Identifiable {
    public let id: String
    public let name: String
    public let description: String
    public let details: String
    public let variants: [MenuVariant]
}

public struct MenuVariant: Decodable, Identifiable {
    public let id: String
    public let size: String
    public let priceKopecks: Int

    public var formattedPrice: String { BYN.format(priceKopecks) }

    var spokenPrice: String {
        let number = NSDecimalNumber(value: priceKopecks).dividing(by: 100)
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "ru_BY")
        formatter.numberStyle = .currencyPlural
        formatter.currencyCode = "BYN"
        return formatter.string(from: number) ?? formattedPrice
    }
}

enum BYN {
    static func format(_ kopecks: Int) -> String {
        let fraction = kopecks % 100
        return String(kopecks / 100) + (fraction == 0 ? "" : String(format: ",%02d", fraction)) + " BYN"
    }
}

public enum PolicyDocument: String, CaseIterable, Identifiable {
    case privacy
    case confidentiality

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .privacy: return "Политика приватности"
        case .confidentiality: return "Политика конфиденциальности"
        }
    }

    public var relatedDocument: PolicyDocument {
        self == .privacy ? .confidentiality : .privacy
    }

    public func load() throws -> VenuePrivacyPolicy {
        switch self {
        case .privacy: return try VenuePrivacyPolicy.loadAppDisclosure()
        case .confidentiality: return try VenuePrivacyPolicy.load()
        }
    }
}

public struct VenuePrivacyPolicy: Decodable {
    public let title: String
    public let effectiveDate: String
    public let sections: [PolicySection]
    public static func load() throws -> VenuePrivacyPolicy { try BundledContent.load("privacy-policy") }
    public static func loadAppDisclosure() throws -> VenuePrivacyPolicy { try BundledContent.load("app-privacy") }
}

public struct PolicySection: Decodable {
    public let title: String
    public let text: String
}

private enum BundledContent {
    static func load<T: Decodable>(_ name: String) throws -> T {
        try JSONDecoder().decode(T.self, from: data(name))
    }

    static func data(_ name: String) throws -> Data {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }
}
