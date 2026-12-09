import SwiftUI

public struct RootView: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter

    @StateObject private var authViewModel: AuthViewModel
    @StateObject private var loyaltyViewModel: LoyaltyViewModel

    public init(container: AppContainer) {
        _authViewModel = StateObject(wrappedValue: AuthViewModel(
            authService: container.authService,
            sessionStorage: container.sessionStorage
        ))
        _loyaltyViewModel = StateObject(wrappedValue: LoyaltyViewModel(
            authService: container.authService,
            discountService: container.discountService,
            sessionStorage: container.sessionStorage
        ))
    }

    public var body: some View {
        GuestTabs(cardHint: cardHint, loyalty: loyaltyContent)
            .task {
                for await profile in container.authService.observeAuthState() {
                    loyaltyViewModel.updateAuthState(profile)
                    authViewModel.updateAuthState(profile)
                    router.navigate(to: profile == nil ? .entry : .main)
                }
            }
    }

    private var cardHint: String {
        guard router.currentRoute == .main else { return "Войти или получить карту" }
        if loyaltyViewModel.needsRegistration { return "Завершить оформление" }
        return loyaltyViewModel.discountCard == nil ? "Открыть карту лояльности" : "Открыть для расчёта"
    }

    private var loyaltyContent: some View {
        ZStack {
            Color.yarSubject95
                .ignoresSafeArea()

            switch router.currentRoute {
            case .splash:
                splashView
            case .entry:
                EntryView(
                    onSignIn: { router.navigate(to: .signIn) },
                    onSignUp: { router.navigate(to: .signUp) }
                )
                .transition(.asymmetric(
                    insertion: .opacity,
                    removal: .opacity
                ))
            case .signIn:
                SignInView(
                    viewModel: authViewModel,
                    onBack: { router.navigate(to: .entry) },
                    onSuccess: { router.navigate(to: .main) }
                )
                .transition(.move(edge: .trailing).combined(with: .opacity))
            case .signUp:
                SignUpView(
                    viewModel: authViewModel,
                    onBack: { router.navigate(to: .entry) },
                    onSuccess: { router.navigate(to: .main) }
                )
                .transition(.move(edge: .trailing).combined(with: .opacity))
            case .main:
                HomeView(viewModel: loyaltyViewModel)
                    .id(authViewModel.currentUser?.id)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: router.currentRoute)
    }

    private var splashView: some View {
        VStack(spacing: 24) {
            YarLogoEmblem(height: 96)
            ProgressView()
                .tint(.yarSecondary)
        }
    }
}

private enum GuestTab: Hashable {
    case home, menu, contacts, loyalty
}

/// Keep the bundled guest experience available even when account setup is unavailable.
struct GuestTabs<Loyalty: View>: View {
    let cardHint: String
    let loyalty: Loyalty
    @StateObject private var catalog = GuestCatalog()
    @State private var selectedTab: GuestTab = .home

    var body: some View {
        GeometryReader { viewport in
            tabs.environment(\.guestMargin, GuestLayout.margin(width: viewport.size.width))
        }
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            GuestHomeView(onMenu: { selectedTab = .menu }, onContacts: { selectedTab = .contacts },
                          onLoyalty: { selectedTab = .loyalty }, cardHint: cardHint, selection: catalog.selection)
                .tabItem { Label("Главная", systemImage: "house") }.tag(GuestTab.home)
            MenuView(catalog: catalog)
                .tabItem { Label("Меню", systemImage: "fork.knife") }.tag(GuestTab.menu)
            ContactsView()
                .tabItem { Label("Контакты", systemImage: "mappin.and.ellipse") }.tag(GuestTab.contacts)
            loyalty
                .tint(.yarSecondary)
                .tabItem { Label("Моя карта", systemImage: "qrcode") }.tag(GuestTab.loyalty)
        }
        .tint(.guestAccent)
        .environment(\.openGuestCard, { selectedTab = .loyalty })
    }
}
