import SwiftUI

/// Luxury dark loyalty card display with tier gradient, dynamic QR code, and pull-to-refresh.
public struct DiscountCardView: View {
    @ObservedObject public var viewModel: LoyaltyViewModel
    @Environment(\.colorSchemeContrast) private var contrast

    public init(viewModel: LoyaltyViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if let card = viewModel.discountCard {
                    cardContent(card: card)
                } else if viewModel.errorMessage == nil {
                    skeletonCardView
                }

                if let error = viewModel.errorMessage {
                    VStack(spacing: 12) {
                        Text(viewModel.discountCard == nil ? "Не удалось загрузить карту" : "Карта не обновилась. Скидка могла измениться")
                            .font(.yarBodySBold)
                            .foregroundColor(.yarSubject00)
                        Text(error)
                            .font(.yarBodySRegular)
                            .foregroundColor(.yarError)
                            .multilineTextAlignment(.center)
                        Button("Повторить попытку") {
                            Task { await viewModel.refresh() }
                        }
                        .frame(minHeight: 44)
                        .disabled(viewModel.isLoading)
                        .tint(.yarSecondary)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity)
                    .background(Color.yarSubject90)
                    .cornerRadius(24)
                }
            }
            .guestColumn()
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .refreshable {
            await viewModel.refresh()
        }
        .background(Color.yarSubject95.ignoresSafeArea())
    }

    // MARK: - Active Card View

    private func cardContent(card: DiscountCard) -> some View {
        VStack(spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    tier(card).fixedSize()
                    Spacer(minLength: 12)
                    discount(card).fixedSize()
                }
                VStack(spacing: 8) {
                    tier(card)
                    discount(card)
                }
            }

            QRCodeView(
                data: card.qrData, size: 190, padding: 14, cornerRadius: 18,
                boxColor: contrast == .increased ? .passSageHighContrast : .passSage
            )
            .layoutPriority(1)
            VStack(spacing: 4) {
                Text("Номер карты").font(.footnote).foregroundColor(.guestMuted)
                Text(card.qrData)
                    .font(.body.monospaced().weight(.medium))
                    .foregroundColor(.guestText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .accessibilityElement(children: .combine)
            Divider().overlay(Color.guestOutline.opacity(0.5))
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    holder(card).fixedSize()
                    Spacer(minLength: 0)
                    YarLogoEmblem(height: 28).accessibilityHidden(true)
                }
                holder(card).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundColor(.guestText)
        .padding(GuestLayout.panelInset)
        .frame(maxWidth: .infinity)
        .yarPassSurface()
    }

    private func holder(_ card: DiscountCard) -> some View {
        Text(card.cardHolder)
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("Держатель карты, " + card.cardHolder)
    }

    private func tier(_ card: DiscountCard) -> some View {
        Text(card.tier.title)
            .font(.yarSection)
            .foregroundStyle(tierGradient(for: card.tier))
            .accessibilityAddTraits(.isHeader)
    }

    private func discount(_ card: DiscountCard) -> some View {
        Text("Скидка " + card.discountLabel).font(.headline.monospacedDigit())
    }

    private func tierGradient(for tier: DiscountTier) -> LinearGradient {
        switch tier {
        case .silver:
            return .yarSilverGradient
        case .gold:
            return .yarGoldGradient
        case .platinum:
            return .yarPlatinumGradient
        case .unknown:
            return .yarSilverGradient
        }
    }

    // MARK: - Skeleton Shimmer View

    private var skeletonCardView: some View {
        VStack(spacing: 16) {
            ShimmerBox(cornerRadius: 8, height: 28)
            ShimmerBox(cornerRadius: 18, height: 218).frame(width: 218)
            ShimmerBox(cornerRadius: 8, height: 20).frame(width: 120)
            ShimmerBox(cornerRadius: 8, height: 24)
        }
        .padding(GuestLayout.panelInset)
        .yarPassSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Карта загружается")
    }

}

#if DEBUG
#Preview("Active Silver Card") {
    let mockAuth = MockAuthService(
        initialUser: UserProfile(
            id: "user_silver",
            name: "Александр",
            lastName: "Белянский",
            email: "user@yarminsk.by",
            phone: "+375291234567"
        )
    )
    let card = DiscountCard(
        id: "D1E2F3A4B5C6",
        userId: "user_silver",
        cardHolder: "АЛЕКСАНДР БЕЛЯНСКИЙ",
        discount: 10.0,
        qrData: "D1E2F3",
        phone: "+375291234567"
    )
    let mockDiscount = MockDiscountService(initialCards: ["user_silver": card])
    let mockStorage = KeychainSessionStorage()
    let viewModel = LoyaltyViewModel(
        authService: mockAuth,
        discountService: mockDiscount,
        sessionStorage: mockStorage
    )
    viewModel.profile = mockAuth.currentUser()
    viewModel.discountCard = card

    return DiscountCardView(viewModel: viewModel)
}

#Preview("Active Gold Card") {
    let mockAuth = MockAuthService(
        initialUser: UserProfile(
            id: "user_gold",
            name: "Максим",
            lastName: "Ковалев",
            email: "gold@yarminsk.by",
            phone: "+375297654321"
        )
    )
    let card = DiscountCard(
        id: "A9B8C7D6E5F4",
        userId: "user_gold",
        cardHolder: "МАКСИМ КОВАЛЕВ",
        discount: 20.0,
        qrData: "A9B8C7",
        phone: "+375297654321"
    )
    let mockDiscount = MockDiscountService(initialCards: ["user_gold": card])
    let mockStorage = KeychainSessionStorage()
    let viewModel = LoyaltyViewModel(
        authService: mockAuth,
        discountService: mockDiscount,
        sessionStorage: mockStorage
    )
    viewModel.profile = mockAuth.currentUser()
    viewModel.discountCard = card

    return DiscountCardView(viewModel: viewModel)
}

#Preview("Loading Skeleton") {
    let mockAuth = MockAuthService()
    let mockDiscount = MockDiscountService()
    let mockStorage = KeychainSessionStorage()
    let viewModel = LoyaltyViewModel(
        authService: mockAuth,
        discountService: mockDiscount,
        sessionStorage: mockStorage
    )
    viewModel.isLoading = true

    return DiscountCardView(viewModel: viewModel)
}
#endif
