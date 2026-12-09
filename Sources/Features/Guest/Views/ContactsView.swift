import SwiftUI
import WebKit
import Network

public struct ContactsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var mapPhase: MapLoadPhase = .idle
    @State private var mapRetryID = 0

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ЖДЁМ В ГОСТИ").font(.yarHeadline3)
                        Text(VenueDetails.address).font(.yarBodyMRegular).textSelection(.enabled)
                    }

                    ZStack {
                        YandexMapView(phase: $mapPhase, retryID: mapRetryID)
                        if mapPhase == .idle || mapPhase == .loading {
                            ProgressView("Загрузка карты…")
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Color.yarSubject90)
                                .accessibilityIdentifier("contacts.mapLoading")
                        } else if mapPhase == .failed {
                            VStack(spacing: 16) {
                                Text("Не удалось загрузить карту. Проверьте интернет. Адрес и телефон доступны ниже.")
                                    .font(.yarBodyXSRegular).foregroundColor(.yarSubject40)
                                    .multilineTextAlignment(.center)
                                Button("Повторить загрузку") { mapRetryID += 1 }
                                    .font(.yarBodySBold)
                                    .accessibilityIdentifier("contacts.retryMap")
                            }
                            .padding(20)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.yarSubject90)
                        }
                    }
                    .frame(height: 280)
                    .background(Color.yarSubject90).cornerRadius(20)
                    .accessibilityLabel("Яндекс Карты: \(VenueDetails.address)")

                    PrimaryButton("МАРШРУТ В ЯНДЕКС КАРТАХ") { openURL(VenueDetails.routeURL) }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("ХОСТЕС").font(.yarBodySBold).foregroundColor(.yarSubject40)
                        Text("Свяжитесь с нами, чтобы забронировать столик или уточнить детали.")
                            .font(.yarBodySRegular)
                        Button { openURL(VenueDetails.phoneURL) } label: {
                            Label(VenueDetails.phone, systemImage: "phone.fill")
                                .font(.yarBodyMBold).foregroundColor(.white)
                        }
                        .padding(.top, 4)
                        .accessibilityIdentifier("contacts.callHostess")
                    }
                    .padding(20).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.yarSubject90).cornerRadius(20)

                    PolicyLinksView(alignment: .leading)
                    Link("Условия использования сервиса Яндекс.Карты", destination: VenueDetails.mapTermsURL)
                        .font(.yarBodyXSRegular).foregroundColor(.yarSubject40)
                }
                .padding(20)
            }
            .background(Color.yarSubject95)
            .navigationTitle("КОНТАКТЫ")
            .onChange(of: scenePhase) { phase in
                if phase == .active && mapPhase == .failed { mapRetryID += 1 }
            }
        }
    }
}

private struct YandexMapView: UIViewRepresentable {
    @Binding var phase: MapLoadPhase
    let retryID: Int

    func makeCoordinator() -> Coordinator { Coordinator(phase: $phase) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.isOpaque = false
        view.backgroundColor = UIColor(Color.yarSubject90)
        view.navigationDelegate = context.coordinator
        context.coordinator.attach(view, retryID: retryID)
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.phase = $phase
        context.coordinator.retryIfRequested(retryID)
    }

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        coordinator.dispose()
        view.navigationDelegate = nil
        view.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var phase: Binding<MapLoadPhase>
        private var state = MapLoadState()
        private weak var webView: WKWebView?
        private var navigation: WKNavigation?
        private var retryID = 0
        private var timeout: DispatchWorkItem?
        private let monitor = NWPathMonitor()
        private var previousPathStatus: NWPath.Status?
        private var disposed = false

        init(phase: Binding<MapLoadPhase>) { self.phase = phase }

        func attach(_ view: WKWebView, retryID: Int) {
            webView = view
            self.retryID = retryID
            monitor.pathUpdateHandler = { [weak self] path in
                guard let self, !self.disposed else { return }
                let reconnected = path.status == .satisfied && self.previousPathStatus != .satisfied
                self.previousPathStatus = path.status
                if reconnected && self.state.phase == .failed { self.load() }
            }
            monitor.start(queue: .main)
            load()
        }

        func retryIfRequested(_ id: Int) {
            guard retryID != id, !disposed else { return }
            retryID = id
            load()
        }

        func dispose() {
            disposed = true
            timeout?.cancel()
            timeout = nil
            navigation = nil
            state.cancel()
            monitor.cancel()
            monitor.pathUpdateHandler = nil
        }

        private func load() {
            guard let webView, !disposed else { return }
            timeout?.cancel()
            navigation = nil
            webView.stopLoading()
            let attempt = state.begin()
            publishPhase()
            var request = URLRequest(url: VenueDetails.mapURL, timeoutInterval: 20)
            request.setValue(VenueDetails.mapReferer, forHTTPHeaderField: "Referer")
            navigation = webView.load(request)
            guard navigation != nil else {
                state.fail(attempt)
                publishPhase()
                return
            }
            let work = DispatchWorkItem { [weak self] in
                guard let self, !self.disposed, self.state.fail(attempt) else { return }
                self.navigation = nil
                self.webView?.stopLoading()
                self.publishPhase()
            }
            timeout = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: work)
        }

        private func resolve(_ incoming: WKNavigation?, success: Bool) {
            guard !disposed, let incoming, incoming === navigation,
                  let attempt = state.attemptID else { return }
            if success { state.finish(attempt) } else { state.fail(attempt) }
            timeout?.cancel()
            timeout = nil
            navigation = nil
            publishPhase()
        }

        private func publishPhase() {
            // Representable updates must not mutate SwiftUI state synchronously.
            let snapshot = state.phase
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.disposed, self.state.phase == snapshot else { return }
                self.phase.wrappedValue = snapshot
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            resolve(navigation, success: true)
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            resolve(navigation, success: false)
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            resolve(navigation, success: false)
        }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            if state.phase == .loaded { _ = state.begin() }
            if let attempt = state.attemptID {
                state.fail(attempt)
                timeout?.cancel()
                timeout = nil
                navigation = nil
                publishPhase()
            }
        }
    }
}
