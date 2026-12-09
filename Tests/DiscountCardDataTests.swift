import XCTest
@testable import YarMinsk

final class DiscountCardDataTests: XCTestCase {
    func testLegacyCardsKeepIDAndQRFallbacksAndOriginalDiscount() throws {
        let card = try FirebaseDiscountService.decodeDiscount([
            "cardHolder": "ИВАН ИВАНОВ", "discount": 17.5, "phone": "+375291234567"
        ], userId: "legacy-owner")
        XCTAssertEqual(card.id, "legacy-owner")
        XCTAssertEqual(card.userId, "legacy-owner")
        XCTAssertEqual(card.qrData, "legacy")
        XCTAssertEqual(card.discount, 17.5)
    }

    func testNumericDiscountBoundsAndFractionalValuesRemainUsable() throws {
        for value in [0.0, 10, 10.001, 17.5, 100] {
            let card = try FirebaseDiscountService.decodeDiscount(["discount": value], userId: "owner")
            XCTAssertEqual(card.discount, value)
            XCTAssertTrue(card.discountLabel.hasSuffix("%"))
        }
    }

    func testMalformedDiscountsAreRejectedRatherThanDefaultedOrClamped() {
        let values: [Any] = [Double.nan, Double.infinity, -Double.infinity, Double.greatestFiniteMagnitude, -1.0, 100.01, true, "10", NSNull()]
        for value in values {
            XCTAssertThrowsError(try FirebaseDiscountService.decodeDiscount(["discount": value], userId: "owner"), "Unexpectedly accepted \(value)")
        }
        XCTAssertThrowsError(try FirebaseDiscountService.decodeDiscount(["cardHolder": "ИВАН"], userId: "owner"))
        XCTAssertThrowsError(try FirebaseDiscountService.decodeDiscount("malformed node", userId: "owner"))
    }

    func testCrossAccountAndMalformedIdentifiersAreRejected() {
        let invalid: [[String: Any]] = [
            ["discount": 10, "userId": "another-user"],
            ["discount": 10, "userId": ""],
            ["discount": 10, "id": ""],
            ["discount": 10, "id": 123],
            ["discount": 10, "qrData": NSNull()],
            ["discount": 10, "cardHolder": false],
            ["discount": 10, "phone": 123]
        ]
        for node in invalid {
            XCTAssertThrowsError(try FirebaseDiscountService.decodeDiscount(node, userId: "owner"))
        }
    }

    func testUnsafeDirectlyConstructedDiscountsHaveSafeDisplayLabels() {
        for discount in [Double.nan, .infinity, -.infinity, .greatestFiniteMagnitude, -1, 101] {
            let card = DiscountCard(id: "card", userId: "owner", cardHolder: "ИВАН", discount: discount)
            XCTAssertEqual(card.discountLabel, "—")
            XCTAssertThrowsError(try card.validate(for: "owner"))
        }
        let card = DiscountCard(id: "card", userId: "owner", cardHolder: "ИВАН", discount: 10)
        XCTAssertEqual(card.discountLabel, "10%")
    }
}
