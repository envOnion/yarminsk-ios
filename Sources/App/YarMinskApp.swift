import SwiftUI
import FirebaseCore
import GoogleSignIn

@main
struct YarMinskApp: App {
    private let container: AppContainer?
    @StateObject private var router = AppRouter()

    init() {
        guard let options = FirebaseConfiguration.loadOptions(
            at: Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist"),
            bundleIdentifier: Bundle.main.bundleIdentifier
        ) else {
            container = nil
            return
        }

        FirebaseApp.configure(options: options)
        container = AppContainer(
            authService: FirebaseAuthService(),
            discountService: FirebaseDiscountService(),
            sessionStorage: KeychainSessionStorage()
        )
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let container {
                    RootView(container: container)
                        .environmentObject(container)
                        .environmentObject(router)
                        .onOpenURL { url in
                            GIDSignIn.sharedInstance.handle(url)
                        }
                } else {
                    GuestTabs(cardHint: "Карта временно недоступна", loyalty: unavailableCard)
                }
            }
            .preferredColorScheme(.dark)
        }
    }

    private var unavailableCard: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("Карта временно недоступна").font(.title2.bold())
                Text("Меню и контакты работают. Если нужна помощь с картой, напишите в поддержку.")
                    .foregroundColor(.guestDescription)
                Link("Написать в поддержку", destination: URL(string: "mailto:kalyannaviesd@gmail.com")!)
                    .frame(minHeight: 44)
            }
            .multilineTextAlignment(.center).padding(24)
        }
        .background(Color.guestBackground)
    }
}
