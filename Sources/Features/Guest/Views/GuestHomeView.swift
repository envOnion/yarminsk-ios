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
            .background(Color.yarSubject95)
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
                Text("ЯР МИНСК").font(.yarGuestTitle).tracking(1).accessibilityAddTraits(.isHeader)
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
                .foregroundColor(.white)
                .padding(18)
                .background(Color.yarSecondary, in: RoundedRectangle(cornerRadius: 16))
            }
            .accessibilityIdentifier("guest.openMenu")

            VStack(spacing: 0) {
                Link(destination: VenueDetails.routeURL) {
                    row("Маршрут", VenueDetails.address, "location", "arrow.up.right")
                }
                Divider().padding(.horizontal, 16)
                Link(destination: VenueDetails.phoneURL) {
                    row("Позвонить", VenueDetails.phone, "phone", "arrow.up.right")
                }
                Divider().padding(.horizontal, 16)
                Button(action: onContacts) {
                    Text("Карта и контакты").font(.callout.weight(.medium))
                        .foregroundColor(.yarMint).frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(Rectangle())
                }
            }
            .background(Color.yarSubject90, in: RoundedRectangle(cornerRadius: 18))

            Button(action: onLoyalty) {
                row("Моя карта", "Программа лояльности", "qrcode", "chevron.right")
                    .background(Color.yarSubject90, in: RoundedRectangle(cornerRadius: 18))
            }
            .accessibilityIdentifier("guest.openCard")

            PolicyLinksView().frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .padding(20)
        .frame(maxWidth: 650)
        .frame(maxWidth: .infinity)
    }

    private func row(_ title: String, _ value: String, _ icon: String, _ arrow: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title2).foregroundColor(.yarMint)
                .frame(width: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline).foregroundColor(.white)
                Text(value).font(.body).foregroundColor(.yarSubject20)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: arrow).foregroundColor(.yarSubject30).accessibilityHidden(true)
        }
        .padding(16).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
