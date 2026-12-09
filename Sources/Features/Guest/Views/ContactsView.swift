import SwiftUI
import WebKit
import Network

public struct ContactsView: View {
    @ScaledMetric(relativeTo: .body) private var mapHeight: CGFloat = 280
    @Environment(\.scenePhase) private var scenePhase
    @State private var mapPhase: MapLoadPhase = .idle
    @State private var mapRetryID = 0

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ContactActions()

                    ZStack {
                        YandexMapView(phase: $mapPhase, retryID: mapRetryID)
                            .accessibilityHidden(mapPhase != .loaded)
                        if mapPhase == .idle || mapPhase == .loading {
                            ProgressView("Загрузка карты…")
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Color.guestSurface)
                                .accessibilityIdentifier("contacts.mapLoading")
                        } else if mapPhase == .failed {
                            VStack(spacing: 16) {
                                Text("Не удалось загрузить карту. Проверьте интернет. Адрес и телефон доступны выше.")
                                    .font(.callout).foregroundColor(.guestMuted)
                                    .multilineTextAlignment(.center)
                                Button { mapRetryID += 1 } label: {
                                    Text("Повторить загрузку").font(.headline).frame(minHeight: 44)
                                }
                                .foregroundColor(.guestAccent)
                                .accessibilityIdentifier("contacts.retryMap")
                            }
                            .padding(20)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.guestSurface)
                        }
                    }
                    .frame(height: mapHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .guestPanel(.guestSurface, radius: 18)

                    // A loaded web page can still have missing tiles on an unstable connection.
                    if mapPhase == .loaded {
                        Button { mapRetryID += 1 } label: {
                            Label("Обновить карту", systemImage: "arrow.clockwise")
                                .font(.callout).frame(minHeight: 44)
                        }
                        .foregroundColor(.guestAccent)
                        .accessibilityIdentifier("contacts.reloadMap")
                    }

                    PolicyLinksView(alignment: .leading, font: .footnote, color: .guestMuted)
                    Link(destination: VenueDetails.mapTermsURL) {
                        Text("Условия использования сервиса Яндекс.Карты")
                            .font(.footnote).foregroundColor(.guestMuted).frame(minHeight: 44)
                    }
                }
                .padding(20)
                .frame(maxWidth: 650)
                .frame(maxWidth: .infinity)
            }
            .background(Color.guestBackground)
            .navigationTitle("Контакты")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: scenePhase) { phase in
                if phase == .active && mapPhase == .failed { mapRetryID += 1 }
            }
        }
    }
}

struct ContactActions: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(VenueDetails.address).font(.title2.bold()).textSelection(.enabled)
                .accessibilityAddTraits(.isHeader)
            Label(VenueDetails.hours, systemImage: "clock").foregroundColor(.guestDescription)
            Text("У блюд своё расписание. Часы подачи указаны в меню.")
                .font(.subheadline).foregroundColor(.guestMuted)
            Text("Хостес · " + VenueDetails.phone).font(.body.weight(.medium))
                .textSelection(.enabled)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { actions }
                VStack(spacing: 10) { actions }
            }
            .buttonStyle(.plain)
        }
        .foregroundColor(.guestText)
    }

    @ViewBuilder private var actions: some View {
        Link(destination: VenueDetails.routeURL) {
            action("Маршрут", "location.fill", .guestActive)
        }
        .accessibilityHint("Открывает маршрут в Яндекс Картах")
        .accessibilityIdentifier("contacts.route")
        Link(destination: VenueDetails.phoneURL) {
            action("Позвонить", "phone.fill", .guestRaised)
        }
        .accessibilityHint(VenueDetails.phone)
        .accessibilityIdentifier("contacts.callHostess")
    }

    private func action(_ title: String, _ icon: String, _ color: Color) -> some View {
        Label(title, systemImage: icon).font(.headline).foregroundColor(.guestText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .guestPanel(color, border: .guestOutline, radius: 15)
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
        view.backgroundColor = UIColor(Color.guestSurface)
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
