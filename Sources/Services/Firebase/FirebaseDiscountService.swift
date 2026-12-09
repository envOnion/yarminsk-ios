import Foundation
import CoreFoundation
import FirebaseDatabase

/// Concrete implementation of `DiscountServiceProtocol` backed by Firebase Realtime Database.
/// Interacts with the `/discount/{userId}` database node.
public final class FirebaseDiscountService: DiscountServiceProtocol, @unchecked Sendable {
    private let customRef: DatabaseReference?

    public init(databaseRef: DatabaseReference? = nil) {
        self.customRef = databaseRef
    }

    private var rootRef: DatabaseReference {
        customRef ?? Database.database().reference()
    }

    public func getDiscount(userId: String) async throws -> DiscountCard? {
        let snapshot = try await rootRef.child("discount").child(userId).getData()

        guard snapshot.exists() else { return nil }
        guard let value = snapshot.value else { throw DiscountCardDataError.invalidData }
        return try Self.decodeDiscount(value, userId: userId)
    }

    /// Keep legacy identifier fallbacks, but reject malformed business data.
    static func decodeDiscount(_ value: Any, userId: String) throws -> DiscountCard {
        guard let dict = value as? [String: Any],
              let number = dict["discount"] as? NSNumber,
              CFGetTypeID(number) != CFBooleanGetTypeID(),
              DiscountCard.isValidDiscount(number.doubleValue) else {
            throw DiscountCardDataError.invalidData
        }
        let id = try string("id", in: dict, fallback: userId)
        let card = DiscountCard(
            id: id,
            userId: try string("userId", in: dict, fallback: userId),
            cardHolder: try string("cardHolder", in: dict, fallback: ""),
            discount: number.doubleValue,
            qrData: try string("qrData", in: dict, fallback: String(id.prefix(6))),
            phone: try string("phone", in: dict, fallback: "")
        )
        try card.validate(for: userId)
        return card
    }

    private static func string(_ key: String, in dict: [String: Any], fallback: String) throws -> String {
        guard let value = dict[key] else { return fallback }
        guard let text = value as? String else { throw DiscountCardDataError.invalidData }
        return text
    }

    public func createDiscount(_ card: DiscountCard) async throws {
        try card.validate(for: card.userId)
        let dict: [String: Any] = [
            "id": card.id,
            "userId": card.userId,
            "cardHolder": card.cardHolder,
            "discount": card.discount,
            "qrData": card.qrData,
            "phone": card.phone
        ]

        try await rootRef.child("discount").child(card.userId).setValue(dict)
    }

    public func deleteDiscount(userId: String) async throws {
        // Await server acknowledgement before removing the authentication account.
        try await rootRef.child("discount").child(userId).removeValue()
    }
}
