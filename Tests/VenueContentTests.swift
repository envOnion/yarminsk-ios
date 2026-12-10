import XCTest
@testable import YarMinsk

final class VenueContentTests: XCTestCase {
    func testPortionQueriesUseEquivalentVolumesAndRequireOneMatchingVariant() throws {
        let menu = try VenueMenu.load()
        func tea(_ query: String) -> [MenuItem] {
            menu.filtered(query: query, categoryID: "tea", browsing: .lunch).flatMap(\.items)
        }
        for size in ["500 мл", "500мл", "0,5 л", "0.5Л", "1 л", "1000 мл"] {
            let matches = tea("Индии золото " + size)
            XCTAssertEqual(matches.map(\.name), ["Золото Индии"], size)
            XCTAssertEqual(matches.first?.variants.count, 2)
        }
        XCTAssertTrue(tea("Золото Индии 50 мл").isEmpty)
        XCTAssertTrue(tea("Золото Индии 500 мл 1 л").isEmpty)
        XCTAssertTrue(tea("Золото Индии 500 г").isEmpty)
        let breakfast = menu.filtered(query: "завтрак 330г", categoryID: "breakfast")
        XCTAssertTrue(breakfast.flatMap(\.items).contains { $0.id == "item-breakfast-1" })
    }

    func testEveryDishRemainsFindableAndBeefMatchesSoup() throws {
        let menu = try VenueMenu.load()
        for item in menu.categories.flatMap(\.items) {
            let matches = menu.filtered(query: item.name, categoryID: nil).flatMap(\.items)
            XCTAssertTrue(matches.contains { $0.id == item.id }, item.name)
        }
        let matches = menu.filtered(query: "говядина", categoryID: nil).flatMap(\.items)
        XCTAssertTrue(matches.contains { $0.name == "Пряный суп с говядиной и овощами" })
        XCTAssertTrue(matches.contains { $0.name == "Тартар из говядины" })
    }

    func testMenuIsBundledWithUniqueIDsAndExcludesRestrictedProducts() throws {
        let menu = try VenueMenu.load()
        let items = menu.categories.flatMap(\.items)
        XCTAssertFalse(items.isEmpty)
        XCTAssertEqual(Set(items.map(\.id)).count, items.count)
        let variants = items.flatMap(\.variants)
        XCTAssertEqual(items.count, 107)
        XCTAssertEqual(variants.count, 123)
        XCTAssertEqual(Set(variants.map(\.id)).count, variants.count)
        XCTAssertTrue(variants.allSatisfy { $0.priceKopecks > 0 })
        let exception = items.filter { $0.id == "item-breakfast-1" && $0.name == "Завтрак Яркальян" }
        XCTAssertEqual(exception.count, 1)
        let fields = menu.categories.map(\.title) + items.flatMap { item in
            [item.id == exception.first?.id ? "" : item.name, item.description, item.details]
        } + variants.map(\.size)
        let content = fields.joined(separator: " ").lowercased()
            .replacingOccurrences(of: "безалкогольный мохито", with: "")
        for forbidden in ["кальян", "табак", "курени", "виски", "водка", "текила", "ликер", "ликёр",
                          "вермут", "пиво", "алкогольный", "prosecco", "jameson", "акция", "byn"] {
            XCTAssertFalse(content.contains(forbidden), "Restricted menu content: \(forbidden)")
        }
    }

    func testPricesAndServiceTimes() throws {
        let menu = try VenueMenu.load()
        let tea = try XCTUnwrap(menu.categories.flatMap(\.items).first { $0.name == "Золото Индии" })
        XCTAssertEqual(tea.variants.map(\.size), ["500 мл", "1 л"])
        XCTAssertEqual(tea.variants.map(\.formattedPrice), ["14 BYN", "25 BYN"])
        XCTAssertEqual(MenuVariant(id: "test", size: "", priceKopecks: 1450).formattedPrice, "14,50 BYN")
        let breakfast = try XCTUnwrap(menu.categories.first { $0.service == .breakfast })
        XCTAssertEqual(breakfast.items.count, 14)
        XCTAssertEqual(breakfast.note, "Пн–пт 09:00–12:00 · Сб–вс 09:00–16:00")
        let lunch = try XCTUnwrap(menu.categories.first { $0.service == .lunch })
        XCTAssertEqual(lunch.items.count, 9)
        XCTAssertEqual(lunch.note, "Пн–пт 12:00–16:00")
        XCTAssertEqual(menu.categories.first { $0.id == "burgers" }?.note, "Пн–пт 16:00–23:00 · Сб–вс 15:00–01:00")
    }

    func testGlobalSearchDetailsScopeAndEmptyState() throws {
        let menu = try VenueMenu.load()
        XCTAssertEqual(menu.filtered(query: "  ", categoryID: nil, browsing: .lunch).map(\.id), ["lunch"])
        XCTAssertEqual(menu.filtered(query: "шафран", categoryID: nil, browsing: .main).map(\.id), ["breakfast"])
        XCTAssertEqual(menu.filtered(query: "Вустерский", categoryID: nil).flatMap(\.items).map(\.id), ["item-breakfast-11"])
        XCTAssertFalse(menu.filtered(query: "щечки хашбраун", categoryID: nil).isEmpty)
        XCTAssertFalse(menu.filtered(query: "айс латте", categoryID: nil).isEmpty)
        XCTAssertTrue(menu.filtered(query: "банановый", categoryID: "tea").isEmpty)
        XCTAssertEqual(menu.filtered(query: "банановый", categoryID: nil, browsing: .main).map(\.id), ["lunch"])
        XCTAssertTrue(menu.filtered(query: "несуществующееблюдо", categoryID: nil).isEmpty)
    }

    func testIngredientFormsPreserveFiltersAndMatchAllWords() throws {
        let menu = try VenueMenu.load()
        func names(_ query: String, _ category: String? = nil) -> [String] {
            menu.filtered(query: query, categoryID: category, browsing: .lunch).flatMap(\.items).map(\.name)
        }
        XCTAssertTrue(names("КРЕВЕТКА").contains("Креветки гриль"))
        XCTAssertEqual(names("креветками"), names("креветка"))
        XCTAssertEqual(names("скрамбл креветка", "breakfast"), ["Скрамбл с тигровыми креветками и зелёным салатом"])
        XCTAssertTrue(names("креветка", "tea").isEmpty)
        XCTAssertTrue(names("креветка шафран").isEmpty)
        XCTAssertTrue(names("креветочный").isEmpty)
        XCTAssertFalse(names("грибы щечки").isEmpty)
        XCTAssertTrue(names("помидор креветки").contains("Креветки гриль"))
    }

    func testRejectsEmptyDamagedAndDuplicateCatalogs() throws {
        for raw in ["", "{", "{}", #"{"updatedAt":"2026-12-09","currency":"BYN","categories":[]}"#] {
            XCTAssertThrowsError(try VenueMenu.decode(Data(raw.utf8)))
        }
        let url = try XCTUnwrap(Bundle.main.url(forResource: "menu", withExtension: "json"))
        let data = try Data(contentsOf: url)
        var root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var groups = try XCTUnwrap(root["categories"] as? [[String: Any]])
        root["categories"] = groups + groups
        XCTAssertThrowsError(try VenueMenu.decode(JSONSerialization.data(withJSONObject: root)))
        groups[0]["items"] = []
        root["categories"] = groups
        XCTAssertThrowsError(try VenueMenu.decode(JSONSerialization.data(withJSONObject: root)))
    }

    func testGuestContactDestinations() {
        XCTAssertEqual(VenueDetails.phoneURL.absoluteString, "tel:+375291455531")
        XCTAssertTrue(VenueDetails.routeURL.absoluteString.contains("53.896262%2C27.552560"))
        XCTAssertEqual(VenueDetails.address, "Минск, ул. Володарского, 18")
    }

    func testSearchFindsIngredientsAndCombinesWithCategorySelection() throws {
        let menu = try VenueMenu.load()
        let shrimp = menu.filtered(query: "  КРЕВЕТКИ  ", categoryID: nil).flatMap(\.items)
        XCTAssertFalse(shrimp.isEmpty)
        XCTAssertTrue(menu.filtered(query: "креветки", categoryID: "coffee").isEmpty)
        XCTAssertFalse(menu.filtered(query: "эспрессо", categoryID: "coffee").isEmpty)
    }

    func testPrivacyAndConfidentialityLoadSeparateBundledDocuments() throws {
        let privacy = try PolicyDocument.privacy.load()
        let confidentiality = try PolicyDocument.confidentiality.load()
        XCTAssertEqual(PolicyDocument.privacy.title, "Политика приватности")
        XCTAssertEqual(PolicyDocument.confidentiality.title, "Политика конфиденциальности")
        XCTAssertEqual(privacy.title, "Политика приватности")
        XCTAssertEqual(confidentiality.title, "Политика конфиденциальности")
        XCTAssertTrue(privacy.sections.contains { $0.title == "Удаление аккаунта" })
        XCTAssertFalse(privacy.sections.contains { $0.title == "Срок хранения данных" })
        XCTAssertTrue(confidentiality.sections.contains { $0.title == "Срок хранения данных" })
        XCTAssertFalse(confidentiality.sections.contains { $0.title == "Удаление аккаунта" })
        XCTAssertEqual(PolicyDocument.privacy.relatedDocument, .confidentiality)
        XCTAssertEqual(PolicyDocument.confidentiality.relatedDocument, .privacy)
    }

    func testFullPolicyIsBundledInsteadOfRequiringAnExternalWebsite() throws {
        let policy = try VenuePrivacyPolicy.load()
        XCTAssertEqual(policy.sections.count, 10)
        XCTAssertTrue(policy.sections.contains { $0.title == "Срок хранения данных" })
        XCTAssertTrue(policy.sections.contains { $0.title == "Предоставление и передача данных" })
        XCTAssertTrue(policy.sections.allSatisfy { !$0.text.isEmpty })
        XCTAssertTrue(policy.sections.contains { $0.text.contains("до 12 месяцев") })
        XCTAssertTrue(policy.sections.contains { $0.text.contains("ЕС/ЕЭЗ") })
        XCTAssertTrue(policy.sections.contains { $0.text.contains("kalyannaviesd@gmail.com") })
    }
}
