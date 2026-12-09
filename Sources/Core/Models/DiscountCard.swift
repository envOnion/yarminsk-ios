import Foundation

public struct DiscountCard: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let userId: String
    public let cardHolder: String
    public let discount: Double
    public let qrData: String
    public let phone: String

    public init(
        id: String,
        userId: String,
        cardHolder: String,
        discount: Double = 10.0,
        qrData: String = "",
        phone: String = ""
    ) {
        self.id = id
        self.userId = userId
        self.cardHolder = cardHolder
        self.discount = discount
        self.qrData = qrData.isEmpty ? String(id.prefix(6)) : qrData
        self.phone = phone
    }

    public static func isValidDiscount(_ value: Double) -> Bool {
        value.isFinite && (0...100).contains(value)
    }

    /// Validate backend data without silently changing a customer's discount.
    public func validate(for expectedUserId: String) throws {
        guard !id.isEmpty, userId == expectedUserId, !userId.isEmpty,
              !qrData.isEmpty, Self.isValidDiscount(discount) else {
            throw DiscountCardDataError.invalidData
        }
    }

    /// Also safe for previews or directly constructed cards that bypass parsing.
    public var discountLabel: String {
        guard Self.isValidDiscount(discount) else { return "—" }
        return discount.formatted(.number.precision(.fractionLength(0...2))) + "%"
    }

    public var tier: DiscountTier {
        DiscountTier.tier(for: discount)
    }
}

public enum DiscountCardDataError: LocalizedError {
    case invalidData

    public var errorDescription: String? {
        "Не удалось прочитать данные карты. Повторите попытку или обратитесь к администратору."
    }
}
