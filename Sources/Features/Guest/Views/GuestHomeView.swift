import SwiftUI

public struct GuestHomeView: View {
    public let onMenu: () -> Void
    public let onContacts: () -> Void
    public let onLoyalty: () -> Void

    public var body: some View {
        NavigationStack {
            ScrollView {
                GuestHomeContent(onMenu: onMenu, onContacts: onContacts, onLoyalty: onLoyalty)
            }
            .background(Color.guestBackground)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct GuestHomeContent: View {
    let onMenu: () -> Void
    let onContacts: () -> Void
    let onLoyalty: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var document: PolicyDocument?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            YarLogoEmblem(height: 40)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Яр Минск")
                .accessibilityAddTraits(.isHeader)

            if typeSize >= .xxLarge {
                VStack(spacing: 12) { shortcuts(stacked: true) }
            } else {
                HStack(spacing: 12) { shortcuts(stacked: false) }
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 0) {
                Link(destination: VenueDetails.routeURL) {
                    row("Маршрут", VenueDetails.address.replacingOccurrences(of: ", ", with: ",\u{00a0}"),
                        "location", "arrow.up.right")
                }
                Divider().overlay(Color.guestLine).padding(.horizontal, 16)
                Link(destination: VenueDetails.phoneURL) {
                    row("Позвонить", VenueDetails.phone, "phone", "arrow.up.right")
                }
                Divider().overlay(Color.guestLine).padding(.horizontal, 16)
                Button(action: onContacts) {
                    Text("Как нас найти").font(.callout.weight(.medium))
                        .foregroundColor(.guestAccent).frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(Rectangle())
                }
            }
            .guestPanel(.guestSurface)

            documents.frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .padding(20)
        .frame(maxWidth: 650)
        .frame(maxWidth: .infinity)
        .sheet(item: $document) { PrivacyPolicyView(document: $0) }
    }

    @ViewBuilder private func shortcuts(stacked: Bool) -> some View {
        Button(action: onMenu) {
            shortcut("Открыть меню", icon: "fork.knife", stacked: stacked)
                .foregroundColor(.guestText)
                .guestPanel(.guestActive, border: .guestOutline)
        }
        .accessibilityIdentifier("guest.openMenu")

        Button(action: onLoyalty) {
            shortcut("Моя карта", icon: "qrcode", stacked: stacked)
                .foregroundColor(.guestBackground)
                .guestPanel(.guestAccent, border: .guestAccent)
        }
        .accessibilityHint("Открывает карту лояльности. Может потребоваться вход.")
        .accessibilityIdentifier("guest.openCard")
    }

    private func shortcut(_ title: String, icon: String, stacked: Bool) -> some View {
        let layout = stacked ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 12))
        return layout {
            Image(systemName: icon)
                .font(.title.weight(.medium))
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, minHeight: stacked ? 64 : 108, maxHeight: stacked ? nil : .infinity)
        .contentShape(Rectangle())
    }

    private var documents: some View {
        Menu {
            ForEach(PolicyDocument.allCases) { policy in
                Button(policy.title) { document = policy }
                    .accessibilityIdentifier("policy.\(policy.rawValue).open")
            }
        } label: {
            HStack(spacing: 6) {
                Text("Документы")
                Image(systemName: "chevron.down").font(.caption).accessibilityHidden(true)
            }
            .font(.footnote.weight(.medium))
            .foregroundColor(.guestMuted)
            .frame(minHeight: 44)
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
        }
        .menuIndicator(.hidden)
        .accessibilityHint("Политика приватности и политика конфиденциальности")
        .accessibilityIdentifier("guest.documents")
    }

    private func row(_ title: String, _ value: String, _ icon: String, _ arrow: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title2).foregroundColor(.guestAccent)
                .frame(width: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline).foregroundColor(.guestText)
                Text(value).font(.body).foregroundColor(.guestMuted)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: arrow).foregroundColor(.guestMuted).accessibilityHidden(true)
        }
        .padding(16).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
