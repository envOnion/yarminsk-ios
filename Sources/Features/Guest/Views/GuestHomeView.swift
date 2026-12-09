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

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 16) {
                Text("ЯР МИНСК").foregroundColor(.guestText).font(.yarGuestTitle).tracking(1).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                YarLogoEmblem(height: 32).accessibilityHidden(true)
            }

            Button(action: onMenu) {
                HStack(spacing: 12) {
                    Label("Открыть меню", systemImage: "fork.knife")
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right").accessibilityHidden(true)
                }
                .font(.title3.weight(.semibold))
                .foregroundColor(.guestText)
                .padding(18)
                .guestPanel(.guestActive, border: .guestOutline)
            }
            .accessibilityIdentifier("guest.openMenu")

            VStack(spacing: 0) {
                Link(destination: VenueDetails.routeURL) {
                    row("Маршрут", VenueDetails.address, "location", "arrow.up.right")
                }
                Divider().overlay(Color.guestLine).padding(.horizontal, 16)
                Link(destination: VenueDetails.phoneURL) {
                    row("Позвонить", VenueDetails.phone, "phone", "arrow.up.right")
                }
                Divider().overlay(Color.guestLine).padding(.horizontal, 16)
                Button(action: onContacts) {
                    Text("Карта и контакты").font(.callout.weight(.medium))
                        .foregroundColor(.guestAccent).frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(Rectangle())
                }
            }
            .guestPanel(.guestSurface)

            Button(action: onLoyalty) {
                row("Моя карта", "Программа лояльности", "qrcode", "chevron.right")
                    .guestPanel(.guestSurface)
            }
            .accessibilityIdentifier("guest.openCard")

            PolicyLinksView(font: .footnote, color: .guestMuted).frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .padding(20)
        .frame(maxWidth: 650)
        .frame(maxWidth: .infinity)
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
