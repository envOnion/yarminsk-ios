import SwiftUI

/// Questionnaire screen shown when the user has not yet registered a loyalty card.
public struct PreRegistrationView: View {
    @ObservedObject public var viewModel: LoyaltyViewModel

    public init(viewModel: LoyaltyViewModel) {
        self.viewModel = viewModel
    }

    private var isNameValid: Bool {
        !viewModel.registrationDraft.firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isLastNameValid: Bool {
        !viewModel.registrationDraft.lastName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isFormValid: Bool {
        isNameValid && isLastNameValid && viewModel.registrationDraft.isPhoneValid && viewModel.registrationDraft.isAgreed
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                // Header section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Оформление карты")
                        .font(.yarHeadline3)
                        .foregroundColor(.yarSubject00)
                        .tracking(1.0)

                    Text("Укажите имя и телефон для карты лояльности.")
                        .font(.yarBodySRegular)
                        .foregroundColor(.yarSubject40)
                }
                .padding(.top, 16)

                // Input fields section
                VStack(spacing: 20) {
                    // Name field
                    YarTextField(
                        placeholder: "Иван",
                        title: "Имя",
                        text: Binding(
                            get: { viewModel.registrationDraft.firstName },
                            set: { viewModel.registrationDraft.firstName = capitalizeFirstLetter($0) }
                        ),
                        keyboardType: .default,
                        textContentType: .givenName,
                        autocapitalization: .words
                    )

                    // Surname field
                    YarTextField(
                        placeholder: "Иванов",
                        title: "Фамилия",
                        text: Binding(
                            get: { viewModel.registrationDraft.lastName },
                            set: { viewModel.registrationDraft.lastName = capitalizeFirstLetter($0) }
                        ),
                        keyboardType: .default,
                        textContentType: .familyName,
                        autocapitalization: .words
                    )

                    // Phone input field
                    PhoneInputField(
                        title: "Номер телефона",
                        phone: $viewModel.registrationDraft.phone,
                        isValid: $viewModel.registrationDraft.isPhoneValid
                    )

                    // The authenticated email is informational; this form cannot change it.
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ЭЛЕКТРОННАЯ ПОЧТА")
                            .font(.yarBodyXSMedium)
                            .foregroundColor(.yarSubject40)
                        Text(viewModel.profile.map { $0.email.isEmpty ? "Не указана" : $0.email } ?? "Не указана")
                            .font(.yarBodySRegular)
                            .foregroundColor(.yarSubject00)
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // Privacy agreement checkbox
                YarCheckbox(
                    "Соглашаюсь на обработку и хранение персональных данных",
                    isChecked: $viewModel.registrationDraft.isAgreed
                )
                .padding(.vertical, 4)
                PolicyLinksView(alignment: .leading)

                // Error message banner
                if let errorMessage = viewModel.errorMessage, !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(.yarBodySRegular)
                        .foregroundColor(.yarError)
                        .multilineTextAlignment(.leading)
                        .padding(.vertical, 4)
                }

                // Register button
                PrimaryButton(
                    "Получить карту",
                    isLoading: viewModel.isLoading
                ) {
                    Task {
                        await viewModel.createCard(
                            name: viewModel.registrationDraft.firstName,
                            lastName: viewModel.registrationDraft.lastName,
                            phone: viewModel.registrationDraft.phone
                        )
                    }
                }
                .disabled(!isFormValid)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.yarSubject95.ignoresSafeArea())
    }

    private func capitalizeFirstLetter(_ text: String) -> String {
        guard let first = text.first else { return "" }
        return String(first).uppercased() + text.dropFirst()
    }
}

#if DEBUG
#Preview {
    let mockAuth = MockAuthService(
        initialUser: UserProfile(
            id: "preview_user_1",
            name: "",
            lastName: "",
            email: "guest@yarminsk.by",
            phone: ""
        )
    )
    let mockDiscount = MockDiscountService()
    let mockStorage = KeychainSessionStorage()
    let viewModel = LoyaltyViewModel(
        authService: mockAuth,
        discountService: mockDiscount,
        sessionStorage: mockStorage
    )

    return PreRegistrationView(viewModel: viewModel)
}
#endif
