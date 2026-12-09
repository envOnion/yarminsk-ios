import XCTest
@testable import YarMinsk

final class VenueContentTests: XCTestCase {
    func testMenuIsBundledWithUniqueIDsAndExcludesRestrictedProducts() throws {
        let menu = try VenueMenu.load()
        let items = menu.categories.flatMap(\.items)
        XCTAssertFalse(items.isEmpty)
        XCTAssertEqual(Set(items.map(\.id)).count, items.count)
        XCTAssertTrue(items.allSatisfy { !$0.name.isEmpty && $0.price > 0 })
        let content = (menu.categories.map(\.title) + items.map { $0.name + " " + $0.description }).joined(separator: " ").lowercased()
        for forbidden in ["кальян", "табак", "курени", "виски", "водка", "текила", "ликер", "ликёр", "вермут", "пиво", "алкогольный", "prosecco", "jameson"] {
            XCTAssertFalse(content.contains(forbidden), "Restricted menu content: \(forbidden)")
        }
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
