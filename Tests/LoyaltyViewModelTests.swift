import XCTest
@testable import YarMinsk

@MainActor
final class LoyaltyViewModelTests: XCTestCase {
    func testDraftSurvivesSameGuestReloadAndClearsWithSession() async {
        let fixture = LoyaltyFixture()
        await fixture.load(card: nil)
        fixture.model.registrationDraft.firstName = "Гость"
        fixture.model.registrationDraft.phone = "+375290000000"
        fixture.model.registrationDraft.isAgreed = true
        let draft = fixture.model.registrationDraft
        await fixture.load(card: nil, index: 1)
        XCTAssertEqual(fixture.model.registrationDraft, draft)
        fixture.model.updateAuthState(nil)
        XCTAssertEqual(fixture.model.registrationDraft, RegistrationDraft())
    }

    func testIdentityChangeClearsVisibleStateSynchronously() async {
        let fixture = LoyaltyFixture()
        await fixture.load(card: fixture.card())
        fixture.model.errorMessage = "old error"
        fixture.auth.profile = UserProfile(id: "another-user")
        fixture.model.updateAuthState(fixture.auth.profile)
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertNil(fixture.model.errorMessage)
        XCTAssertFalse(fixture.model.needsRegistration)
        XCTAssertFalse(fixture.model.isLoading)
        XCTAssertEqual(fixture.model.profile?.id, "another-user")
        fixture.model.updateAuthState(nil)
        XCTAssertNil(fixture.model.profile)
    }

    func testLateLoadCannotRestoreCardAfterSignOut() async {
        let fixture = LoyaltyFixture()
        let load = Task { await fixture.model.loadData() }
        await fixture.discount.waitForReads(1)
        await fixture.model.signOut()
        await fixture.discount.completeRead(0, with: .success(fixture.card()))
        await load.value
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertNil(fixture.model.profile)
        XCTAssertNil(fixture.model.errorMessage)
        XCTAssertNil(fixture.storage.getToken())
    }

    func testLateSignOutCompletionDoesNotClearNewAccountSession() async {
        let fixture = LoyaltyFixture()
        await fixture.load(card: fixture.card())
        let gate = ProfileUpdateGate()
        fixture.auth.signOutHandler = { _ = await gate.wait() }
        let signOut = Task { await fixture.model.signOut() }
        await gate.waitUntilStarted()
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertNil(fixture.model.profile)
        fixture.auth.profile = UserProfile(id: "another-user")
        fixture.model.updateAuthState(fixture.auth.profile)
        fixture.storage.saveToken("another-user")
        await gate.complete(UserProfile(id: "owner"))
        await signOut.value
        XCTAssertEqual(fixture.model.profile?.id, "another-user")
        XCTAssertEqual(fixture.storage.getToken(), "another-user")
        XCTAssertFalse(fixture.model.isLoading)
    }

    func testReturningToSameUIDStillRejectsPriorSessionRequest() async {
        let fixture = LoyaltyFixture()
        let load = Task { await fixture.model.loadData() }
        await fixture.discount.waitForReads(1)
        fixture.auth.profile = nil
        fixture.model.updateAuthState(nil)
        fixture.auth.profile = UserProfile(id: "owner")
        fixture.model.updateAuthState(fixture.auth.profile)
        await fixture.discount.completeRead(0, with: .success(fixture.card()))
        await load.value
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertFalse(fixture.model.needsRegistration)
    }

    func testLateOldAccountReadDoesNotOverwriteNewAccountOrLoadingState() async {
        let fixture = LoyaltyFixture()
        let oldLoad = Task { await fixture.model.loadData() }
        await fixture.discount.waitForReads(1)
        fixture.auth.profile = UserProfile(id: "another-user")
        fixture.model.updateAuthState(fixture.auth.profile)
        let newLoad = Task { await fixture.model.loadData() }
        await fixture.discount.waitForReads(2)
        await fixture.discount.completeRead(0, with: .success(fixture.card()))
        await oldLoad.value
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertTrue(fixture.model.isLoading)
        await fixture.discount.completeRead(1, with: .success(fixture.card(userId: "another-user")))
        await newLoad.value
        XCTAssertEqual(fixture.model.discountCard?.userId, "another-user")
        XCTAssertFalse(fixture.model.isLoading)
    }

    func testLiveIdentityCheckProtectsRefreshBeforeObserverRuns() async {
        let fixture = LoyaltyFixture()
        await fixture.load(card: fixture.card())
        let refresh = Task { await fixture.model.refresh() }
        await fixture.discount.waitForReads(2)
        fixture.auth.profile = nil // The RootView observer has not received this yet.
        await fixture.discount.completeRead(1, with: .success(fixture.card()))
        await refresh.value
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertNil(fixture.model.profile)
    }

    func testNewerRefreshWinsWhenSameAccountReadsFinishOutOfOrder() async {
        let fixture = LoyaltyFixture()
        let oldLoad = Task { await fixture.model.loadData() }
        await fixture.discount.waitForReads(1)
        let newLoad = Task { await fixture.model.refresh() }
        await fixture.discount.waitForReads(2)
        await fixture.discount.completeRead(1, with: .success(fixture.card(discount: 20)))
        await newLoad.value
        await fixture.discount.completeRead(0, with: .success(fixture.card(discount: 10)))
        await oldLoad.value
        XCTAssertEqual(fixture.model.discountCard?.discount, 20)
    }

    func testFailedLoadHasErrorRatherThanRegistrationAndRetryCanLoadCard() async {
        let fixture = LoyaltyFixture()
        let failed = Task { await fixture.model.loadData() }
        await fixture.discount.waitForReads(1)
        await fixture.discount.completeRead(0, with: .failure(AuthServiceError.underlying("Нет связи")))
        await failed.value
        XCTAssertEqual(fixture.model.errorMessage, "Нет связи")
        XCTAssertFalse(fixture.model.needsRegistration)
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertFalse(fixture.model.isLoading)
        await fixture.load(card: fixture.card(), index: 1)
        XCTAssertNotNil(fixture.model.discountCard)
        XCTAssertNil(fixture.model.errorMessage)
    }

    func testConfirmedMissingCardShowsRegistrationOnlyAfterSuccessfulRead() async {
        let fixture = LoyaltyFixture()
        await fixture.load(card: nil)
        XCTAssertTrue(fixture.model.needsRegistration)
        XCTAssertNil(fixture.model.errorMessage)
    }

    func testFailedReloadDoesNotKeepStaleRegistrationState() async {
        let fixture = LoyaltyFixture()
        await fixture.load(card: nil)
        XCTAssertTrue(fixture.model.needsRegistration)
        let reload = Task { await fixture.model.loadData() }
        await fixture.discount.waitForReads(2)
        XCTAssertFalse(fixture.model.needsRegistration)
        await fixture.discount.completeRead(1, with: .failure(AuthServiceError.underlying("Нет связи")))
        await reload.value
        XCTAssertFalse(fixture.model.needsRegistration)
        XCTAssertEqual(fixture.model.errorMessage, "Нет связи")
    }

    func testCrossAccountResponseAndInvalidDiscountAreRejected() async {
        let fixture = LoyaltyFixture()
        await fixture.load(card: fixture.card(userId: "another-user"))
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertNotNil(fixture.model.errorMessage)
        await fixture.load(card: fixture.card(discount: .infinity), index: 1)
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertNotNil(fixture.model.errorMessage)
        XCTAssertFalse(fixture.model.needsRegistration)
    }

    func testIdentityChangeDuringProfileUpdatePreventsCardWrite() async {
        let fixture = LoyaltyFixture()
        let gate = ProfileUpdateGate()
        fixture.auth.updateHandler = { await gate.wait() }
        let create = Task { await fixture.model.createCard(name: "Иван", lastName: "Иванов", phone: "+375291234567") }
        await gate.waitUntilStarted()
        fixture.auth.profile = UserProfile(id: "another-user")
        fixture.model.updateAuthState(fixture.auth.profile)
        await gate.complete(UserProfile(id: "owner"))
        await create.value
        let written = await fixture.discount.createdCards
        XCTAssertTrue(written.isEmpty)
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertEqual(fixture.model.profile?.id, "another-user")
    }

    func testProfileReturnedForAnotherUIDDoesNotCreateCard() async {
        let fixture = LoyaltyFixture()
        fixture.auth.updateHandler = { UserProfile(id: "another-user") }
        await fixture.model.createCard(name: "Иван", lastName: "Иванов", phone: "+375291234567")
        let written = await fixture.discount.createdCards
        XCTAssertTrue(written.isEmpty)
        XCTAssertNotNil(fixture.model.errorMessage)
    }

    func testLateCreateAcknowledgementCannotRestoreCardAfterSignOut() async {
        let fixture = LoyaltyFixture()
        let create = Task { await fixture.model.createCard(name: "  Иван ", lastName: " Иванов ", phone: "+375291234567") }
        await fixture.discount.waitForWrites(1)
        await fixture.model.signOut()
        await fixture.discount.completeWrite(0)
        await create.value
        XCTAssertNil(fixture.model.discountCard)
        XCTAssertNil(fixture.model.profile)
        XCTAssertFalse(fixture.model.isLoading)
        let written = await fixture.discount.createdCards
        XCTAssertEqual(written.first?.userId, "owner")
        XCTAssertEqual(written.first?.discount, 10)
        XCTAssertEqual(written.first?.cardHolder, "ИВАН ИВАНОВ")
    }

    func testOldFailureCannotDisplayErrorForNewIdentity() async {
        let fixture = LoyaltyFixture()
        let load = Task { await fixture.model.loadData() }
        await fixture.discount.waitForReads(1)
        fixture.auth.profile = UserProfile(id: "another-user")
        fixture.model.updateAuthState(fixture.auth.profile)
        await fixture.discount.completeRead(0, with: .failure(AuthServiceError.underlying("Old account failure")))
        await load.value
        XCTAssertNil(fixture.model.errorMessage)
        XCTAssertEqual(fixture.model.profile?.id, "another-user")
    }
}

@MainActor
private final class LoyaltyFixture {
    let auth = LoyaltyAuthService()
    let discount = ControlledLoyaltyDiscountService()
    let storage = TestSessionStorage(token: "owner")
    let model: LoyaltyViewModel
    init() {
        model = LoyaltyViewModel(authService: auth, discountService: discount, sessionStorage: storage)
    }
    func card(userId: String = "owner", discount: Double = 10) -> DiscountCard {
        DiscountCard(id: "card-\(userId)", userId: userId, cardHolder: "ИВАН ИВАНОВ", discount: discount, qrData: "QR-\(userId)")
    }
    func load(card: DiscountCard?, index: Int = 0) async {
        let task = Task { await model.loadData() }
        await discount.waitForReads(index + 1)
        await discount.completeRead(index, with: .success(card))
        await task.value
    }
}

private actor ControlledLoyaltyDiscountService: DiscountServiceProtocol {
    private var reads: [CheckedContinuation<DiscountCard?, Error>] = []
    private var writes: [CheckedContinuation<Void, Error>] = []
    private var readWaiters: [(Int, CheckedContinuation<Void, Never>)] = []
    private var writeWaiters: [(Int, CheckedContinuation<Void, Never>)] = []
    private(set) var createdCards: [DiscountCard] = []

    func getDiscount(userId: String) async throws -> DiscountCard? {
        try await withCheckedThrowingContinuation { continuation in
            reads.append(continuation)
            let ready = readWaiters.filter { $0.0 <= reads.count }
            readWaiters.removeAll { $0.0 <= reads.count }
            ready.forEach { $0.1.resume() }
        }
    }
    func createDiscount(_ card: DiscountCard) async throws {
        try await withCheckedThrowingContinuation { continuation in
            createdCards.append(card)
            writes.append(continuation)
            let ready = writeWaiters.filter { $0.0 <= writes.count }
            writeWaiters.removeAll { $0.0 <= writes.count }
            ready.forEach { $0.1.resume() }
        }
    }
    func deleteDiscount(userId: String) async throws {}
    func waitForReads(_ count: Int) async {
        if reads.count >= count { return }
        await withCheckedContinuation { readWaiters.append((count, $0)) }
    }
    func waitForWrites(_ count: Int) async {
        if writes.count >= count { return }
        await withCheckedContinuation { writeWaiters.append((count, $0)) }
    }
    func completeRead(_ index: Int, with result: Result<DiscountCard?, Error>) {
        reads[index].resume(with: result)
    }
    func completeWrite(_ index: Int) { writes[index].resume() }
}

private actor ProfileUpdateGate {
    private var completion: CheckedContinuation<UserProfile, Never>?
    private var startWaiter: CheckedContinuation<Void, Never>?
    func wait() async -> UserProfile {
        await withCheckedContinuation {
            completion = $0
            startWaiter?.resume()
            startWaiter = nil
        }
    }
    func waitUntilStarted() async {
        if completion != nil { return }
        await withCheckedContinuation { startWaiter = $0 }
    }
    func complete(_ profile: UserProfile) { completion?.resume(returning: profile); completion = nil }
}

private final class LoyaltyAuthService: AuthServiceProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var storedProfile: UserProfile? = UserProfile(id: "owner", email: "guest@example.com")
    var profile: UserProfile? {
        get { lock.withLock { storedProfile } }
        set { lock.withLock { storedProfile = newValue } }
    }
    var updateHandler: (() async -> UserProfile)?
    var signOutHandler: (() async throws -> Void)?
    func currentUser() -> UserProfile? { profile }
    func observeAuthState() -> AsyncStream<UserProfile?> { AsyncStream { $0.yield(profile) } }
    func updateProfile(name: String, lastName: String, phone: String) async throws -> UserProfile {
        if let updateHandler { return await updateHandler() }
        guard var user = profile else { throw AuthServiceError.notAuthenticated }
        user.name = name
        user.lastName = lastName
        user.phone = phone
        profile = user
        return user
    }
    func signOut() async throws {
        if let signOutHandler { try await signOutHandler(); return }
        profile = nil
    }
    func sendPasswordReset(email: String) async throws {}
    func accountDeletionProvider() -> AccountDeletionProvider { .password }
    func reauthenticateForDeletion(credential: AccountDeletionCredential) async throws {}
    func deleteAccount(appleAuthorizationCode: String?) async throws { profile = nil }
    func signInWithEmail(email: String, password: String) async throws -> UserProfile { throw AuthServiceError.cancelled }
    func signUpWithEmail(email: String, password: String) async throws -> UserProfile { throw AuthServiceError.cancelled }
    func signInWithApple(idToken: String, rawNonce: String, fullName: PersonNameComponents?) async throws -> UserProfile { throw AuthServiceError.cancelled }
    func signInWithGoogle(idToken: String, accessToken: String) async throws -> UserProfile { throw AuthServiceError.cancelled }
}
