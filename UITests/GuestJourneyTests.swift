import XCTest

final class GuestJourneyTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments += ["-isolatedGuestSelection", "-AppleLanguages", "(ru)", "-AppleLocale", "ru_BY"]
        app.launch()
    }

    private func element(_ id: String) -> XCUIElement {
        let element = app.descendants(matching: .any)[id].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 8), "Missing \(id)")
        return element
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testHomeAlignmentAndVisiblePrimaryActions() {
        let card = element("guest.openCard")
        let menu = element("guest.openMenu")
        let contacts = element("guest.contacts")
        let mark = element("guest.emblem")
        XCTAssertTrue(card.isHittable)
        XCTAssertTrue(menu.isHittable)
        XCTAssertEqual(mark.frame.midX, card.frame.midX, accuracy: 1)
        XCTAssertLessThanOrEqual(mark.frame.maxY, card.frame.minY)
        XCTAssertEqual(card.frame.minX, menu.frame.minX, accuracy: 1)
        XCTAssertEqual(card.frame.maxX, menu.frame.maxX, accuracy: 1)
        XCTAssertEqual(contacts.frame.midX, card.frame.midX, accuracy: 1)
        XCTAssertGreaterThanOrEqual(menu.frame.height, 44)
        XCTAssertLessThanOrEqual(card.frame.width, 561)
    }

    func testCenteredDocumentsBelowContactsShowBothPolicies() {
        let documents = element("guest.documents")
        let phone = element("guest.call")
        if !documents.isHittable { app.swipeUp() }
        XCTAssertTrue(documents.isHittable)
        XCTAssertEqual(documents.label, "Документы")
        XCTAssertGreaterThanOrEqual(documents.frame.width, 44)
        XCTAssertGreaterThanOrEqual(documents.frame.height, 44)
        XCTAssertGreaterThanOrEqual(documents.frame.minY, phone.frame.maxY)
        XCTAssertEqual(documents.frame.midX, phone.frame.midX, accuracy: 1)
        XCTAssertLessThanOrEqual(documents.frame.maxY, app.tabBars.firstMatch.frame.minY)
        documents.tap()
        for title in ["Политика приватности", "Политика конфиденциальности"] {
            let policy = app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
            XCTAssertTrue(policy.waitForExistence(timeout: 4))
        }
    }

    func testHomeAndContactActionsAreAvailableWithoutSigningIn() {
        XCTAssertTrue(element("guest.openMenu").isHittable)
        XCTAssertTrue(element("guest.openCard").isHittable)
        capture("Главная")
        element("guest.contacts").tap()
        XCTAssertTrue(element("contacts.route").isEnabled)
        XCTAssertTrue(element("contacts.callHostess").isEnabled)
        capture("Контакты")
    }

    func testSearchBothSizesAndOpenCardFromSelection() throws {
        #if DEBUG
        element("guest.openMenu").tap()
        let field = element("menu.search")
        capture("Меню")
        field.tap()
        field.typeText("Золото Индии 0,5 л")
        let hide = app.buttons["Скрыть клавиатуру"]
        if hide.exists { hide.tap() }
        let small = element("choice.plus.item-832462334-1/ml-500")
        XCTAssertGreaterThanOrEqual(small.frame.height, 44)
        XCTAssertGreaterThanOrEqual(small.frame.width, 44)
        small.tap()
        element("choice.plus.item-832462334-1/ml-1000").tap()
        element("choice.open").tap()
        XCTAssertEqual(element("choice.total").label, "39 BYN")
        capture("Мой выбор")
        element("choice.openCard").tap()
        let card = app.tabBars.buttons["Моя карта"]
        let selected = NSPredicate(format: "selected == true")
        let ready = XCTNSPredicateExpectation(predicate: selected, object: card)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed)
        app.tabBars.buttons["Главная"].tap()
        element("choice.open").tap()
        XCTAssertEqual(element("choice.total").label, "39 BYN")
        #else
        throw XCTSkip("This test uses the isolated Debug selection.")
        #endif
    }
}
