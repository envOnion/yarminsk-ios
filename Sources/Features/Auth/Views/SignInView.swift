import SwiftUI

/// Sign-in screen with email and password authentication.
public struct SignInView: View {
    @ObservedObject public var viewModel: AuthViewModel
    public var onBack: (() -> Void)?
    public var onSuccess: (() -> Void)?

    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss

    public init(
        viewModel: AuthViewModel,
        onBack: (() -> Void)? = nil,
        onSuccess: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.onBack = onBack
        self.onSuccess = onSuccess
    }

    private var emailValidationMessage: String? {
        if !viewModel.email.isEmpty && !viewModel.isEmailValid {
            return "Некорректный формат email"
        }
        return nil
    }

    private var passwordValidationMessage: String? {
        return nil
    }

    public var body: some View {
        ZStack {
            Color.yarSubject95
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                headerView

                ScrollView {
                    VStack(spacing: 16) {
                        // Error banner
                        if let errorMessage = viewModel.errorMessage {
                            errorBanner(errorMessage)
                        }

                        SocialEntryButtons(viewModel: viewModel, onSuccess: finishSignIn)
                        Text("Или по электронной почте")
                            .font(.subheadline).foregroundColor(.guestMuted)

                        // Input fields
                        VStack(spacing: 20) {
                            YarTextField(
                                placeholder: "example@mail.com",
                                title: "Почта",
                                text: $viewModel.email,
                                errorMessage: emailValidationMessage,
                                keyboardType: .emailAddress,
                                textContentType: .emailAddress,
                                autocapitalization: .never,
                                autocorrectionDisabled: true
                            )

                            YarTextField(
                                placeholder: "Введите пароль",
                                title: "Пароль",
                                text: $viewModel.password,
                                isSecure: true,
                                errorMessage: passwordValidationMessage,
                                textContentType: .password,
                                autocapitalization: .never,
                                autocorrectionDisabled: true
                            )
                        }
                        .disabled(viewModel.isLoading)

                        VStack(spacing: 12) {
                            Button {
                                Task { await viewModel.sendPasswordReset() }
                            } label: {
                                HStack(spacing: 8) {
                                    if viewModel.isResettingPassword {
                                        ProgressView().tint(.yarSecondary)
                                    }
                                    Text(viewModel.isResettingPassword ? "Отправляем письмо…" : "Забыли пароль?")
                                        .font(.callout.weight(.semibold))
                                }
                                .foregroundColor(.yarSecondary)
                                .frame(minHeight: 44)
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isLoading)
                            .accessibilityIdentifier("auth.resetPassword")

                            if let message = viewModel.passwordResetMessage {
                                Text(message)
                                    .font(.yarBodySRegular)
                                    .foregroundColor(.yarSubject20)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("auth.resetPassword.success")
                            }
                        }

                        // Action Button
                        PrimaryButton("Войти", isLoading: viewModel.isLoading && !viewModel.isResettingPassword) {
                            Task {
                                if await viewModel.signInWithEmail() { finishSignIn() }
                            }
                        }
                        .disabled(!viewModel.isSignInFormValid || viewModel.isLoading)
                        .padding(.top, 8)

                        // Navigate to Sign Up
                        VStack(spacing: 0) {
                            Text("Нет аккаунта?")
                                .font(.yarBodyXSRegular)
                                .foregroundColor(.yarSubject40)

                            Button(action: {
                                viewModel.resetForm()
                                router.navigate(to: .signUp)
                            }) {
                                Text("Зарегистрироваться")
                                    .font(.callout.weight(.semibold))
                                    .frame(minHeight: 44)
                                    .foregroundColor(.yarSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.top, 12)
                    }
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    .padding(.bottom, 32)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(spacing: 12) {
            Button(action: handleBack) {
                Image(systemName: "chevron.left").font(.headline)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Назад")
            Text("Вход").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Spacer()
        }
        .foregroundColor(.guestText)
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    // MARK: - Error Banner

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundColor(.yarError)
                .font(.system(size: 20))

            Text(message)
                .font(.yarBodySRegular)
                .foregroundColor(.yarSubject00)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            Button(action: {
                viewModel.clearError()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.yarSubject40)
                    .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Закрыть сообщение")
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(Color.yarError.opacity(0.12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.yarError.opacity(0.4), lineWidth: 1)
        )
        .cornerRadius(12)
        .animation(.easeInOut(duration: 0.2), value: viewModel.errorMessage)
    }

    // MARK: - Back Navigation

    private func finishSignIn() {
        if let onSuccess { onSuccess() } else { router.navigate(to: .main) }
    }

    private func handleBack() {
        viewModel.resetForm()
        if let onBack {
            onBack()
        } else {
            router.navigate(to: .entry)
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("SignInView Default") {
    let mockAuth = MockAuthService()
    let mockStorage = KeychainSessionStorage()
    let vm = AuthViewModel(authService: mockAuth, sessionStorage: mockStorage)
    return SignInView(viewModel: vm)
        .environmentObject(AppRouter())
}

#Preview("SignInView with Error") {
    let mockAuth = MockAuthService()
    let mockStorage = KeychainSessionStorage()
    let vm = AuthViewModel(authService: mockAuth, sessionStorage: mockStorage)
    vm.email = "bad_user@domain.com"
    vm.password = "123456"
    vm.errorMessage = "Неверный email или пароль"
    return SignInView(viewModel: vm)
        .environmentObject(AppRouter())
}

#Preview("SignInView Loading") {
    let mockAuth = MockAuthService()
    let mockStorage = KeychainSessionStorage()
    let vm = AuthViewModel(authService: mockAuth, sessionStorage: mockStorage)
    vm.email = "test@example.com"
    vm.password = "secret123"
    vm.isLoading = true
    return SignInView(viewModel: vm)
        .environmentObject(AppRouter())
}
#endif
