import XCTest
@testable import YarMinsk

final class MenuSelectionTests: XCTestCase {
    func testMissingPortionsNeverLookFreeAndPartialAmountIsLabelled() throws {
        let menu = try VenueMenu.load()
        let tea = try XCTUnwrap(menu.categories.first { $0.id == "tea" }?.items.first?.variants.first)
        let salad = try XCTUnwrap(menu.categories.first { $0.id == "salads" }?.items.first?.variants.first)
        let saved = MenuSelection(menu: menu, file: file)
        saved.setQuantity(2, for: tea.id)
        let updated = VenueMenu(updatedAt: menu.updatedAt, currency: menu.currency,
                                categories: menu.categories.filter { $0.id != "tea" })
        let list = MenuSelection(menu: updated, file: file)
        XCTAssertEqual(list.missingCount, 2)
        XCTAssertFalse(list.hasAvailable)
        XCTAssertFalse(list.summaryAmount.contains("BYN"))
        XCTAssertFalse(list.spokenSummary.contains("BYN"))
        list.setQuantity(1, for: salad.id)
        XCTAssertTrue(list.hasAvailable)
        XCTAssertEqual(list.totalKopecks, salad.priceKopecks)
        XCTAssertTrue(list.summaryAmount.contains(salad.formattedPrice))
        XCTAssertTrue(list.spokenSummary.contains("доступных"))
        list.setQuantity(0, for: tea.id)
        XCTAssertFalse(list.hasMissing)
        list.undoRemoval()
        XCTAssertTrue(list.hasMissing)
    }

    private var directory: URL!
    private var file: URL { directory.appendingPathComponent("selection.json") }

    override func setUp() {
        super.setUp()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
        super.tearDown()
    }

    func testGuestCatalogSharesChangesAndHandlesUnavailableMenu() throws {
        let menu = try VenueMenu.load()
        let catalog = GuestCatalog(menu: menu, file: file)
        let home = try XCTUnwrap(catalog.selection)
        let browser = try XCTUnwrap(catalog.selection)
        let variant = try XCTUnwrap(menu.categories.first?.items.first?.variants.first)
        browser.setQuantity(2, for: variant.id)
        XCTAssertEqual(home.count, 2)
        XCTAssertEqual(home.totalKopecks, 2 * variant.priceKopecks)
        home.clear()
        XCTAssertTrue(browser.entries.isEmpty)
        home.undoRemoval()
        XCTAssertEqual(browser.quantity(for: variant.id), 2)
        let unavailable = GuestCatalog(menu: nil, file: file)
        XCTAssertNil(unavailable.menu)
        XCTAssertNil(unavailable.selection)
        XCTAssertEqual(GuestCatalog(menu: menu, file: file).selection?.count, 2)
    }

    func testRealMenuKeepsDifferentSizesAndRestoresWithoutAnAccount() throws {
        let menu = try VenueMenu.load()
        let tea = try XCTUnwrap(menu.categories.flatMap(\.items).first { $0.name == "Золото Индии" })
        let small = try XCTUnwrap(tea.variants.first { $0.size == "500 мл" })
        let large = try XCTUnwrap(tea.variants.first { $0.size == "1 л" })
        let salad = try XCTUnwrap(menu.filtered(query: "Цезарь с курицей", categoryID: nil).first?.items.first?.variants.first)
        let selection = MenuSelection(menu: menu, file: file)
        selection.setQuantity(1, for: salad.id)
        selection.setQuantity(1, for: small.id)
        selection.setQuantity(2, for: small.id)
        selection.setQuantity(1, for: large.id)
        XCTAssertEqual(selection.entries.map(\.id), [salad.id, small.id, large.id])
        XCTAssertEqual(selection.count, 4)
        XCTAssertEqual(selection.totalKopecks, 8200)
        XCTAssertNil(selection.notice)
        let restored = MenuSelection(menu: menu, file: file)
        XCTAssertEqual(restored.entries, selection.entries)
        XCTAssertEqual(restored.totalKopecks, 8200)
        XCTAssertFalse(restored.canUndo)
    }

    func testRemoveClearUndoAndNewEdit() {
        let selection = MenuSelection(menu: menu(), file: file)
        selection.setQuantity(2, for: "tea/small")
        selection.setQuantity(1, for: "tea/large")
        let original = selection.entries
        selection.setQuantity(0, for: "tea/small")
        XCTAssertEqual(selection.count, 1)
        XCTAssertTrue(selection.canUndo)
        selection.undoRemoval()
        XCTAssertEqual(selection.entries, original)
        selection.clear()
        XCTAssertTrue(MenuSelection(menu: menu(), file: file).entries.isEmpty)
        selection.undoRemoval()
        XCTAssertEqual(MenuSelection(menu: menu(), file: file).entries, original)
        selection.setQuantity(0, for: "tea/large")
        selection.setQuantity(3, for: "tea/small")
        selection.undoRemoval()
        XCTAssertEqual(selection.count, 3)
        XCTAssertFalse(selection.canUndo)
    }

    func testUsesCurrentPriceAndExcludesMissingPortionFromTotal() throws {
        let selection = MenuSelection(menu: menu(), file: file)
        selection.setQuantity(2, for: "tea/small")
        selection.setQuantity(1, for: "tea/large")
        let changed = MenuSelection(menu: menu(price: 1555, includeLarge: false), file: file)
        XCTAssertEqual(changed.entries.first?.lastPrice, 1400)
        XCTAssertEqual(changed.product(for: "tea/small")?.variant.priceKopecks, 1555)
        XCTAssertTrue(changed.hasMissing)
        XCTAssertNil(changed.product(for: "tea/large"))
        XCTAssertEqual(BYN.format(changed.totalKopecks), "31,10 BYN")
        changed.setQuantity(2, for: "tea/large")
        XCTAssertEqual(changed.quantity(for: "tea/large"), 1)
        changed.setQuantity(0, for: "tea/large")
        XCTAssertFalse(changed.hasMissing)
        changed.setQuantity(3, for: "tea/small")
        XCTAssertEqual(changed.entries.first?.lastPrice, 1555)
        XCTAssertEqual(BYN.format(changed.totalKopecks), "46,65 BYN")
    }

    func testQuantityBoundsAndUnknownIDs() {
        let selection = MenuSelection(menu: menu(), file: file)
        selection.setQuantity(1, for: "unknown")
        selection.setQuantity(-1, for: "tea/small")
        XCTAssertTrue(selection.entries.isEmpty)
        selection.setQuantity(999, for: "tea/small")
        selection.setQuantity(1000, for: "tea/small")
        XCTAssertEqual(selection.count, 999)
        XCTAssertEqual(selection.totalKopecks, 999 * 1400)
    }

    func testDamagedFileDoesNotPreventStartingAgain() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: file)
        let selection = MenuSelection(menu: menu(), file: file)
        XCTAssertNotNil(selection.notice)
        XCTAssertTrue(selection.entries.isEmpty)
        selection.setQuantity(1, for: "tea/small")
        XCTAssertNil(selection.notice)
        XCTAssertEqual(MenuSelection(menu: menu(), file: file).count, 1)
    }

    func testRestoreRejectsDuplicatesAndInvalidQuantitiesAndNeverTrustsStoredPrice() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let row: [String: Any] = ["id": "tea/small", "name": "Чай", "size": "500 мл", "lastPrice": 1, "quantity": 2]
        var invalid = row
        invalid["id"] = "tea/large"
        invalid["quantity"] = 1000
        let data = try JSONSerialization.data(withJSONObject: ["version": 1, "entries": [row, row, invalid]])
        try data.write(to: file)
        let selection = MenuSelection(menu: menu(), file: file)
        XCTAssertNotNil(selection.notice)
        XCTAssertEqual(selection.count, 2)
        XCTAssertEqual(selection.totalKopecks, 2800)
    }

    func testWriteFailureKeepsInMemoryListAndReportsProblem() throws {
        try Data().write(to: directory)
        let selection = MenuSelection(menu: menu(), file: file)
        selection.setQuantity(1, for: "tea/small")
        XCTAssertEqual(selection.totalKopecks, 1400)
        XCTAssertNotNil(selection.notice)
    }

    private func menu(price: Int = 1400, includeLarge: Bool = true) -> VenueMenu {
        var variants = [MenuVariant(id: "tea/small", size: "500 мл", priceKopecks: price)]
        if includeLarge {
            variants.append(MenuVariant(id: "tea/large", size: "1 л", priceKopecks: 2500))
        }
        let item = MenuItem(id: "tea", name: "Чай", description: "", details: "", variants: variants)
        return VenueMenu(updatedAt: "2026-12-09", currency: "BYN", categories: [
            MenuCategory(id: "drinks", service: .main, title: "Чай", note: nil, items: [item])
        ])
    }
}
