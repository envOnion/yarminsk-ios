import XCTest
import FirebaseAuth
@testable import YarMinsk

@MainActor
final class AuthViewModelTests: XCTestCase {
    func testSessionEndClearsFormAndMessages() async {
        let model = AuthViewModel(authService: MockAuthService(), sessionStorage: TestSessionStorage())
        model.email = "old@example.invalid"
        model.password = "sample"
        model.errorMessage = "Old message"
        model.updateAuthState(nil)
        XCTAssertTrue(model.email.isEmpty)
        XCTAssertTrue(model.password.isEmpty)
        XCTAssertNil(model.errorMessage)
        XCTAssertNil(model.passwordResetMessage)
    }

    func testPhoneCountryAndNationalFormats() async {
        for input in ["8 (029) 000-00-00", "+375 29 000 00 00", "375290000000", "290000000"] {
            let entry = PhoneEntry(input, country: .belarus)
            XCTAssertTrue(entry.isValid, input)
            XCTAssertEqual(entry.international, "+375290000000")
        }
        XCTAssertEqual(PhoneEntry("+7 900 000 00 00", country: .belarus).international, "+79000000000")
        XCTAssertEqual(PhoneEntry("8 900 000 00 00", country: .russia).international, "+79000000000")
        XCTAssertEqual(PhoneEntry("71", country: .belarus).country, .belarus)
        XCTAssertEqual(PhoneEntry("7000000000", country: .russia).digits, "7000000000")
    }

    func testPhoneRejectsExcessDigitsAndAmbiguousPastes() async {
        for input in ["+3752900000001", "+790000000001", "+44201234567", "29x0000000", "29", ""] {
            XCTAssertFalse(PhoneEntry(input, country: .belarus).isValid, input)
        }
        XCTAssertFalse(PhoneEntry("89000000000", country: .belarus).isValid)
        XCTAssertFalse(PhoneEntry("9000000000", country: .belarus, localOnly: true).isValid)
    }

    func testSavedUIDDoesNotRestoreAuthentication() {
        let storage = TestSessionStorage(token: "stale-uid")
        let model = AuthViewModel(authService: MockAuthService(), sessionStorage: storage)
        XCTAssertFalse(model.isAuthenticated)
        XCTAssertNil(model.currentUser)
        XCTAssertNil(storage.getToken())
    }

    func testSignUpAndAuthStateChangesKeepSessionConsistent() async {
        let service = MockAuthService(simulatedDelayNanoseconds: 0)
        let storage = TestSessionStorage()
        let model = AuthViewModel(authService: service, sessionStorage: storage)
        model.email = " guest@example.com "
        model.password = "test-pass-123"
        let succeeded = await model.signUpWithEmail()
        XCTAssertTrue(succeeded)
        XCTAssertEqual(model.currentUser?.email, "guest@example.com")
        XCTAssertTrue(model.isAuthenticated)
        XCTAssertTrue(model.password.isEmpty)
        model.updateAuthState(nil)
        XCTAssertFalse(model.isAuthenticated)
        XCTAssertNil(model.currentUser)
        XCTAssertNil(storage.getToken())
    }

    func testShortExistingPasswordCanBeSubmittedForSignIn() async {
        let service = RecordingAuthService()
        let model = AuthViewModel(authService: service, sessionStorage: TestSessionStorage())
        model.email = "guest@example.com"
        model.password = "short"
        XCTAssertTrue(model.isSignInFormValid)
        XCTAssertFalse(model.isFormValid)
        let succeeded = await model.signInWithEmail()
        XCTAssertTrue(succeeded)
        XCTAssertEqual(service.lastPassword, "short")
    }

    func testSocialSignInExchangesTokensReturnedByProvider() async {
        let service = RecordingAuthService()
        let provider = TestSocialSignInProvider()
        let model = AuthViewModel(authService: service, sessionStorage: TestSessionStorage(), socialSignInProvider: provider)
        let googleSucceeded = await model.signInWithGoogle()
        XCTAssertTrue(googleSucceeded)
        XCTAssertEqual(service.googleIDToken, "provider-google-id")
        XCTAssertEqual(service.googleAccessToken, "provider-google-access")
        model.updateAuthState(nil)
        let appleSucceeded = await model.signInWithApple()
        XCTAssertTrue(appleSucceeded)
        XCTAssertEqual(service.appleIDToken, "provider-apple-id")
        XCTAssertEqual(service.appleNonce, "provider-nonce")
    }

    func testCancelledSocialSignInDoesNotAuthenticateOrDisplayError() async {
        let service = RecordingAuthService()
        let provider = TestSocialSignInProvider()
        provider.error = AuthServiceError.cancelled
        let model = AuthViewModel(authService: service, sessionStorage: TestSessionStorage(), socialSignInProvider: provider)
        let succeeded = await model.signInWithGoogle()
        XCTAssertFalse(succeeded)
        XCTAssertFalse(model.isLoading)
        XCTAssertFalse(model.isAuthenticated)
        XCTAssertNil(model.errorMessage)
        XCTAssertNil(service.googleIDToken)
    }

    func testFailedSignInDoesNotReportSuccessWithAnExistingSession() async {
        let service = RecordingAuthService()
        service.profile = UserProfile(id: "existing", name: "", lastName: "", email: "guest@example.com", phone: "")
        service.error = AuthServiceError.invalidCredentials
        let model = AuthViewModel(authService: service, sessionStorage: TestSessionStorage())
        model.email = "guest@example.com"
        model.password = "wrong-password"
        let succeeded = await model.signInWithEmail()
        XCTAssertFalse(succeeded)
        XCTAssertEqual(model.errorMessage, "Неверный email или пароль")
        XCTAssertFalse(model.isLoading)
    }

    func testPasswordResetRejectsInvalidEmailWithoutContactingService() async {
        let service = RecordingAuthService()
        let model = AuthViewModel(authService: service, sessionStorage: TestSessionStorage())
        model.email = "not-an-email"
        let succeeded = await model.sendPasswordReset()
        XCTAssertFalse(succeeded)
        XCTAssertEqual(model.errorMessage, "Введите корректный адрес электронной почты")
        XCTAssertNil(service.passwordResetEmail)
        XCTAssertNil(model.passwordResetMessage)
        XCTAssertFalse(model.isLoading)
        XCTAssertFalse(model.isResettingPassword)
    }

    func testPasswordResetUsesNormalizedEmailAndDoesNotAuthenticate() async {
        let service = RecordingAuthService()
        let storage = TestSessionStorage()
        let model = AuthViewModel(authService: service, sessionStorage: storage)
        model.email = " guest@example.com \n"
        model.password = "entered-password"
        let succeeded = await model.sendPasswordReset()
        XCTAssertTrue(succeeded)
        XCTAssertEqual(service.passwordResetEmail, "guest@example.com")
        XCTAssertTrue(model.passwordResetMessage?.hasPrefix("Если аккаунт с этим email существует") == true)
        XCTAssertNil(model.errorMessage)
        XCTAssertFalse(model.isAuthenticated)
        XCTAssertNil(model.currentUser)
        XCTAssertNil(storage.getToken())
        XCTAssertEqual(model.password, "entered-password")
        XCTAssertFalse(model.isLoading)
        XCTAssertFalse(model.isResettingPassword)
    }

    func testPasswordResetNetworkFailureCanBeRetried() async {
        let service = RecordingAuthService()
        service.error = AuthServiceError.underlying("Проверьте подключение к интернету")
        let model = AuthViewModel(authService: service, sessionStorage: TestSessionStorage())
        model.email = "guest@example.com"
        let failed = await model.sendPasswordReset()
        XCTAssertFalse(failed)
        XCTAssertEqual(model.errorMessage, "Проверьте подключение к интернету")
        XCTAssertNil(model.passwordResetMessage)
        XCTAssertFalse(model.isLoading)
        XCTAssertFalse(model.isResettingPassword)
        service.error = nil
        let retried = await model.sendPasswordReset()
        XCTAssertTrue(retried)
        XCTAssertNil(model.errorMessage)
        XCTAssertNotNil(model.passwordResetMessage)
    }

    func testPasswordResetBlocksDuplicateResetAndConcurrentAuthentication() async {
        let gate = AuthOperationGate()
        let service = RecordingAuthService()
        service.beforePasswordReset = { await gate.pause() }
        let provider = TestSocialSignInProvider()
        let model = AuthViewModel(authService: service, sessionStorage: TestSessionStorage(), socialSignInProvider: provider)
        model.email = "guest@example.com"
        model.password = "valid-password"
        let first = Task { await model.sendPasswordReset() }
        await gate.waitUntilStarted()
        XCTAssertTrue(model.isLoading)
        XCTAssertTrue(model.isResettingPassword)
        let duplicate = await model.sendPasswordReset()
        let signIn = await model.signInWithEmail()
        let signUp = await model.signUpWithEmail()
        let apple = await model.signInWithApple()
        let google = await model.signInWithGoogle()
        XCTAssertFalse(duplicate)
        XCTAssertFalse(signIn)
        XCTAssertFalse(signUp)
        XCTAssertFalse(apple)
        XCTAssertFalse(google)
        XCTAssertEqual(service.passwordResetCount, 1)
        XCTAssertNil(service.lastPassword)
        XCTAssertNil(service.appleIDToken)
        XCTAssertNil(service.googleIDToken)
        await gate.resume()
        let succeeded = await first.value
        XCTAssertTrue(succeeded)
        XCTAssertFalse(model.isLoading)
        XCTAssertFalse(model.isResettingPassword)
    }

    func testAuthenticationInProgressBlocksPasswordReset() async {
        let gate = AuthOperationGate()
        let service = RecordingAuthService()
        service.beforeSignIn = { await gate.pause() }
        let model = AuthViewModel(authService: service, sessionStorage: TestSessionStorage())
        model.email = "guest@example.com"
        model.password = "valid-password"
        let authentication = Task { await model.signInWithEmail() }
        await gate.waitUntilStarted()
        let reset = await model.sendPasswordReset()
        XCTAssertFalse(reset)
        XCTAssertNil(service.passwordResetEmail)
        XCTAssertFalse(model.isResettingPassword)
        await gate.resume()
        let succeeded = await authentication.value
        XCTAssertTrue(succeeded)
        XCTAssertTrue(model.isAuthenticated)
    }

    func testFirebasePasswordResetDoesNotRevealMissingAccounts() {
        let notFound = NSError(domain: AuthErrors.domain, code: AuthErrorCode.userNotFound.rawValue)
        XCTAssertNil(FirebaseAuthService.localizedPasswordResetError(notFound))
        let network = NSError(domain: AuthErrors.domain, code: AuthErrorCode.networkError.rawValue)
        XCTAssertTrue(FirebaseAuthService.localizedPasswordResetError(network)?.localizedDescription.contains("интернет") == true)
        let invalidEmail = NSError(domain: AuthErrors.domain, code: AuthErrorCode.invalidEmail.rawValue)
        XCTAssertEqual(FirebaseAuthService.localizedPasswordResetError(invalidEmail)?.localizedDescription, "Введите корректный адрес электронной почты")
    }

    func testAppleNonceIsRandomAndHasCorrectSHA256Challenge() throws {
        let first = try SocialSignInProvider.randomNonce()
        let second = try SocialSignInProvider.randomNonce()
        XCTAssertEqual(first.count, 32)
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(SocialSignInProvider.sha256("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    func testFirebaseErrorsHaveActionableRussianMessages() {
        let wrongPassword = NSError(domain: AuthErrors.domain, code: AuthErrorCode.wrongPassword.rawValue)
        let error = FirebaseAuthService.localizedAuthError(wrongPassword)
        XCTAssertEqual(error.localizedDescription, "Неверный email или пароль")
        let network = NSError(domain: AuthErrors.domain, code: AuthErrorCode.networkError.rawValue)
        XCTAssertTrue(FirebaseAuthService.localizedAuthError(network).localizedDescription.contains("интернет"))
    }
}

final class TestSessionStorage: SessionStorageProtocol, @unchecked Sendable {
    private var token: String?
    init(token: String? = nil) { self.token = token }
    func saveToken(_ token: String) { self.token = token }
    func getToken() -> String? { token }
    func clearToken() { token = nil }
}

@MainActor
private final class TestSocialSignInProvider: SocialSignInProviding {
    var error: Error?
    func signInWithGoogle() async throws -> GoogleSignInTokens {
        if let error { throw error }
        return GoogleSignInTokens(idToken: "provider-google-id", accessToken: "provider-google-access")
    }
    func signInWithApple() async throws -> AppleSignInTokens {
        if let error { throw error }
        return AppleSignInTokens(idToken: "provider-apple-id", rawNonce: "provider-nonce", fullName: nil)
    }
}

private final class RecordingAuthService: AuthServiceProtocol, @unchecked Sendable {
    var profile: UserProfile?
    var error: Error?
    var lastPassword: String?
    var googleIDToken: String?
    var googleAccessToken: String?
    var appleIDToken: String?
    var appleNonce: String?
    var passwordResetEmail: String?
    var passwordResetCount = 0
    var beforePasswordReset: (@Sendable () async -> Void)?
    var beforeSignIn: (@Sendable () async -> Void)?
    func currentUser() -> UserProfile? { profile }
    func observeAuthState() -> AsyncStream<UserProfile?> { AsyncStream { $0.yield(profile) } }
    func signInWithEmail(email: String, password: String) async throws -> UserProfile {
        lastPassword = password
        await beforeSignIn?()
        return try result(email: email)
    }
    func signUpWithEmail(email: String, password: String) async throws -> UserProfile { try result(email: email) }
    func sendPasswordReset(email: String) async throws {
        passwordResetEmail = email
        passwordResetCount += 1
        await beforePasswordReset?()
        if let error { throw error }
    }
    func signInWithApple(idToken: String, rawNonce: String, fullName: PersonNameComponents?) async throws -> UserProfile {
        appleIDToken = idToken
        appleNonce = rawNonce
        return try result(email: "apple@example.com")
    }
    func signInWithGoogle(idToken: String, accessToken: String) async throws -> UserProfile {
        googleIDToken = idToken
        googleAccessToken = accessToken
        return try result(email: "google@example.com")
    }
    func updateProfile(name: String, lastName: String, phone: String) async throws -> UserProfile { try result(email: "guest@example.com") }
    func signOut() async throws { if let error { throw error }; profile = nil }
    func accountDeletionProvider() -> AccountDeletionProvider { .password }
    func reauthenticateForDeletion(credential: AccountDeletionCredential) async throws { if let error { throw error } }
    func deleteAccount(appleAuthorizationCode: String?) async throws { if let error { throw error }; profile = nil }
    private func result(email: String) throws -> UserProfile {
        if let error { throw error }
        let user = UserProfile(id: "test-user", name: "", lastName: "", email: email, phone: "")
        profile = user
        return user
    }
}

private actor AuthOperationGate {
    private var started = false
    private var startWaiters: [CheckedContinuation<Void, Never>] = []
    private var completion: CheckedContinuation<Void, Never>?

    func pause() async {
        guard !started else { return }
        await withCheckedContinuation { continuation in
            completion = continuation
            started = true
            startWaiters.forEach { $0.resume() }
            startWaiters.removeAll()
        }
    }

    func waitUntilStarted() async {
        guard !started else { return }
        await withCheckedContinuation { startWaiters.append($0) }
    }

    func resume() {
        completion?.resume()
        completion = nil
    }
}
