import SwiftUI

public struct GuestHomeView: View {
    public let onMenu: () -> Void
    public let onContacts: () -> Void
    public let onLoyalty: () -> Void
    let cardHint: String
    let selection: MenuSelection?

    public var body: some View {
        NavigationStack {
            GuestHomeContent(onMenu: onMenu, onContacts: onContacts, onLoyalty: onLoyalty,
                             cardHint: cardHint, selection: selection)
                .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct GuestHomeContent: View {
    let onMenu: () -> Void
    let onContacts: () -> Void
    let onLoyalty: () -> Void
    let cardHint: String
    let selection: MenuSelection?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { viewport in
            // The tab bar and safe areas are already outside the available height.
            let short = GuestLayout.isShort(height: viewport.size.height)
            let room = typeSize.isAccessibilitySize ? 0 : GuestLayout.room(height: viewport.size.height)
            ScrollView {
                VStack(spacing: 0) {
                    GuestBrandHeader(size: viewport.size)
                    card(minHeight: 80 + 72 * room)
                    menu(short: short).padding(.top, short ? 8 : 12)
                    if let selection {
                        SelectionBar(selection: selection, onHome: true)
                    }
                    Spacer(minLength: 12).frame(maxHeight: 38 + 22 * room)
                    contacts(rowHeight: 46 + 22 * room, short: short)
                    PolicyMenu()
                }
                .frame(minHeight: viewport.size.height, alignment: .top)
                .guestColumn()
            }
        }
        .background(Color.guestBackground)
        .foregroundColor(.guestText)
        .buttonStyle(.plain)
    }

    private func card(minHeight: CGFloat) -> some View {
        Button(action: onLoyalty) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Моя карта").font(.title.bold())
                    Text(cardHint).font(.body).foregroundColor(.guestText)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "qrcode").font(.system(size: 32, weight: .medium))
                        .foregroundStyle(Color.passSage)
                        .frame(width: GuestLayout.trailingIcon, height: 44)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, GuestLayout.panelInset).padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .yarPassSurface()
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("guest.openCard")
    }

    private func menu(short: Bool) -> some View {
        Button(action: onMenu) {
            HStack(spacing: 12) {
                Image(systemName: "fork.knife").frame(width: GuestLayout.leadingIcon).accessibilityHidden(true)
                Text("Открыть меню").fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "arrow.right").frame(width: GuestLayout.trailingIcon).accessibilityHidden(true)
            }
            .font(.headline)
            .foregroundColor(.guestText)
            .padding(.horizontal, GuestLayout.panelInset).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: short ? 48 : 56)
            .guestPanel(.guestActive, border: .guestOutline, radius: 15)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("guest.openMenu")
    }

    private func contacts(rowHeight: CGFloat, short: Bool) -> some View {
        VStack(spacing: 0) {
            Button(action: onContacts) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(VenueDetails.street).font(.title2.bold())
                        Text(VenueDetails.city + " · " + VenueDetails.hours)
                            .font(.subheadline).foregroundColor(.guestMuted)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").frame(width: GuestLayout.trailingIcon).font(.footnote).foregroundColor(.guestMuted)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, short ? 10 : 16).contentShape(Rectangle())
            }
            .accessibilityLabel(VenueDetails.address + ", " + VenueDetails.hours)
            .accessibilityHint("Открыть контакты и карту местности")
            .accessibilityIdentifier("guest.contacts")
            Divider().overlay(Color.guestLine)
            Link(destination: VenueDetails.routeURL) {
                row("Маршрут", icon: "location", height: rowHeight)
            }
            .accessibilityHint("Проложить маршрут в Яндекс Картах")
            Divider().overlay(Color.guestLine)
            Link(destination: VenueDetails.phoneURL) {
                row(VenueDetails.phone, icon: "phone", height: rowHeight)
            }
            .accessibilityLabel("Позвонить, " + VenueDetails.phone)
            .accessibilityIdentifier("guest.call")
        }
        .padding(.horizontal, GuestLayout.panelInset).padding(.bottom, short ? 0 : 4)
        .guestPanel(.guestSurface, radius: 18)
    }

    private func row(_ title: String, icon: String, height: CGFloat) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundColor(.guestAccent).frame(width: GuestLayout.leadingIcon).accessibilityHidden(true)
            Text(title).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right").frame(width: GuestLayout.trailingIcon).font(.footnote).foregroundColor(.guestMuted).accessibilityHidden(true)
        }
        .font(.body.weight(.medium))
        .padding(.vertical, 8).frame(minHeight: height).contentShape(Rectangle())
    }
}
