import SwiftUI

/// Welcome and landing screen of the application.
public struct EntryView: View {
    public var onSignIn: (() -> Void)?
    public var onSignUp: (() -> Void)?

    @EnvironmentObject private var router: AppRouter

    public init(
        onSignIn: (() -> Void)? = nil,
        onSignUp: (() -> Void)? = nil
    ) {
        self.onSignIn = onSignIn
        self.onSignUp = onSignUp
    }

    public var body: some View {
        GeometryReader { viewport in
            ScrollView {
                VStack(spacing: 20) {
                    Spacer(minLength: 12)
                    YarLogoEmblem(height: 48).accessibilityLabel("Яр Минск")
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "qrcode")
                            .font(.largeTitle)
                            .foregroundStyle(Color.passSage)
                            .accessibilityHidden(true)
                        Text("Моя карта").font(.title.bold()).accessibilityAddTraits(.isHeader)
                        Text("Войдите, чтобы показать QR-код при расчёте. Если вы у нас впервые, создайте аккаунт.")
                            .font(.body).foregroundColor(.guestDescription)
                    }
                    .padding(22).frame(maxWidth: .infinity, alignment: .leading).yarPassSurface()
                    VStack(spacing: 12) {
                        PrimaryButton("Войти") { handleSignInTap() }
                        OutlineButton("Зарегистрироваться", borderColor: .primary) { handleSignUpTap() }
                    }
                    Spacer(minLength: 8)
                    PolicyMenu()
                }
                .foregroundColor(.guestText)
                .padding(20)
                .frame(maxWidth: 540, minHeight: viewport.size.height)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Color.guestBackground)
    }

    // MARK: - Handlers

    private func handleSignInTap() {
        if let onSignIn {
            onSignIn()
        } else {
            router.navigate(to: .signIn)
        }
    }

    private func handleSignUpTap() {
        if let onSignUp {
            onSignUp()
        } else {
            router.navigate(to: .signUp)
        }
    }
}

// MARK: - Previews

#Preview("EntryView Default") {
    EntryView()
        .environmentObject(AppRouter())
}

#Preview("Privacy Policy Sheet") {
    PrivacyPolicyView()
}
