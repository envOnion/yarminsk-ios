import Foundation
import SwiftUI

struct RegistrationDraft: Equatable {
    var firstName = ""
    var lastName = ""
    var phone = ""
    var isPhoneValid = false
    var isAgreed = false
}

/// Loyalty data is scoped to the authenticated UID and to the latest request.
@MainActor
public final class LoyaltyViewModel: ObservableObject {
    @Published var registrationDraft = RegistrationDraft()
    @Published public var profile: UserProfile?
    @Published public var discountCard: DiscountCard?
    @Published public var isLoading: Bool = false
    @Published public var errorMessage: String? = nil
    @Published public var needsRegistration: Bool = false

    private let authService: AuthServiceProtocol
    private let discountService: DiscountServiceProtocol
    private let sessionStorage: SessionStorageProtocol
    private var hasPreparedDraft = false
    private var userId: String?
    private var requestId = UUID()

    public init(
        authService: AuthServiceProtocol,
        discountService: DiscountServiceProtocol,
        sessionStorage: SessionStorageProtocol
    ) {
        self.authService = authService
        self.discountService = discountService
        self.sessionStorage = sessionStorage
    }

    /// Called synchronously by the auth observer before showing another account.
    public func updateAuthState(_ user: UserProfile?) {
        let nextId = user?.id.isEmpty == false ? user?.id : nil
        if userId != nextId {
            requestId = UUID()
            hasPreparedDraft = false
            registrationDraft = RegistrationDraft()
            discountCard = nil
            needsRegistration = false
            errorMessage = nil
            isLoading = false
        }
        userId = nextId
        profile = nextId == nil ? nil : user
    }

    public func loadData() async {
        updateAuthState(authService.currentUser())
        guard let userId else { return }
        // Registration is shown only after a successful read confirms no card.
        needsRegistration = false
        let request = beginRequest()
        defer { finishRequest(request) }

        do {
            let card = try await discountService.getDiscount(userId: userId)
            guard accepts(request, userId: userId) else { return }
            try card?.validate(for: userId)
            discountCard = card
            needsRegistration = card == nil
            if card != nil {
                registrationDraft = RegistrationDraft()
                hasPreparedDraft = false
            } else if !hasPreparedDraft {
                registrationDraft.firstName = profile?.name ?? ""
                registrationDraft.lastName = profile?.lastName ?? ""
                registrationDraft.phone = profile?.phone ?? ""
                hasPreparedDraft = true
            }
        } catch {
            guard accepts(request, userId: userId) else { return }
            errorMessage = error.localizedDescription
        }
    }

    public func createCard(name: String, lastName: String, phone: String) async {
        updateAuthState(authService.currentUser())
        guard let userId, !isLoading else { return }
        let request = beginRequest()
        defer { finishRequest(request) }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLastName = lastName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPhone = phone.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            let updatedProfile = try await authService.updateProfile(
                name: trimmedName, lastName: trimmedLastName, phone: trimmedPhone
            )
            guard accepts(request, userId: userId) else { return }
            guard updatedProfile.id == userId else { throw DiscountCardDataError.invalidData }
            profile = updatedProfile

            let cardId = UUID().uuidString
            let card = DiscountCard(
                id: cardId,
                userId: userId,
                cardHolder: "\(trimmedName) \(trimmedLastName)".uppercased(),
                discount: 10.0,
                qrData: String(cardId.prefix(6)).uppercased(),
                phone: trimmedPhone
            )
            try await discountService.createDiscount(card)
            guard accepts(request, userId: userId) else { return }
            discountCard = card
            registrationDraft = RegistrationDraft()
            hasPreparedDraft = false
            needsRegistration = false
        } catch {
            guard accepts(request, userId: userId) else { return }
            errorMessage = error.localizedDescription
        }
    }

    public func refresh() async {
        await loadData()
    }

    public func signOut() async {
        // Invalidate in-flight reads/writes before yielding to the auth service.
        requestId = UUID()
        updateAuthState(nil)
        let request = beginRequest()
        defer { finishRequest(request) }
        do {
            try await authService.signOut()
            guard requestId == request, authService.currentUser() == nil else { return }
            sessionStorage.clearToken()
        } catch {
            guard requestId == request else { return }
            updateAuthState(authService.currentUser())
            errorMessage = error.localizedDescription
        }
    }

    private func beginRequest() -> UUID {
        requestId = UUID()
        isLoading = true
        errorMessage = nil
        return requestId
    }

    private func accepts(_ request: UUID, userId: String) -> Bool {
        guard requestId == request else { return false }
        guard authService.currentUser()?.id == userId else {
            updateAuthState(authService.currentUser())
            return false
        }
        return self.userId == userId
    }

    private func finishRequest(_ request: UUID) {
        if requestId == request { isLoading = false }
    }
}
