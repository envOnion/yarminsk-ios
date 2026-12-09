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
                    VStack(spacing: 20) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                        Text("Не удалось запустить приложение")
                            .font(.title2)
                        Text("Возникла ошибка настройки приложения. Обратитесь в поддержку.")
                            .multilineTextAlignment(.center)
                        Link("Написать в поддержку", destination: URL(string: "mailto:kalyannaviesd@gmail.com")!)
                    }
                    .padding(24)
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}
