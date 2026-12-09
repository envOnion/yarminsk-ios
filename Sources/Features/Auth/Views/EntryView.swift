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
                VStack(spacing: 0) {
                    GuestBrandHeader(size: viewport.size)
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Text("Моя карта").font(.title.bold()).accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 0)
                            Image(systemName: "qrcode")
                                .font(.system(size: 32, weight: .medium))
                                .frame(width: GuestLayout.trailingIcon)
                                .foregroundStyle(Color.passSage)
                                .accessibilityHidden(true)
                        }
                        Text("Войдите, чтобы показать QR-код при расчёте. Если вы у нас впервые, создайте аккаунт.")
                            .font(.body).foregroundColor(.guestDescription)
                    }
                    .padding(GuestLayout.panelInset).frame(maxWidth: .infinity, alignment: .leading).yarPassSurface()
                    VStack(spacing: 12) {
                        PrimaryButton("Войти") { handleSignInTap() }
                        OutlineButton("Зарегистрироваться", borderColor: .primary) { handleSignUpTap() }
                    }
                    .padding(.top, 20)
                    Spacer(minLength: 16)
                    PolicyMenu()
                }
                .foregroundColor(.guestText)
                .padding(.bottom, 12)
                .frame(minHeight: viewport.size.height)
                .guestColumn()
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
