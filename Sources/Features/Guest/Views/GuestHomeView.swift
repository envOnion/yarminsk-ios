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
            let room = min(1, max(0, (viewport.size.height - 480) / 320))
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 14).frame(maxHeight: 18 + 46 * room + max(0, viewport.size.height - 760) * 0.45)
                    YarLogoEmblem(height: 38 + 12 * room)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Яр Минск")
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 16).frame(maxHeight: 22 + 24 * room)
                    card(minHeight: 100 + 58 * room)
                    menu.padding(.top, 12)
                    if let selection {
                        SelectionBar(selection: selection, onHome: true)
                    }
                    Spacer(minLength: 16).frame(maxHeight: 20 + 30 * room)
                    contacts(rowHeight: 52 + 12 * room)
                    Spacer(minLength: 8)
                    PolicyMenu().accessibilityIdentifier("guest.documents").padding(.bottom, 4 + 8 * room)
                }
                .padding(.horizontal, viewport.size.width < 350 ? 16 : 20)
                .frame(maxWidth: 600, minHeight: viewport.size.height)
                .frame(maxWidth: .infinity)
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
                        .frame(width: 56, height: 56)
                        .accessibilityHidden(true)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .background(alignment: .trailing) {
                YarLogoEmblem(height: 118).opacity(0.05).offset(x: 38, y: -16)
                    .accessibilityHidden(true).allowsHitTesting(false)
            }
            .yarPassSurface()
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("guest.openCard")
    }

    private var menu: some View {
        Button(action: onMenu) {
            HStack(spacing: 12) {
                Image(systemName: "fork.knife").accessibilityHidden(true)
                Text("Открыть меню").fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "arrow.right").accessibilityHidden(true)
            }
            .font(.headline)
            .foregroundColor(.white)
            .padding(.horizontal, 20).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56)
            .guestPanel(.guestActive, border: .guestOutline, radius: 15)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("guest.openMenu")
    }

    private func contacts(rowHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            Button(action: onContacts) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(VenueDetails.street).font(.title2.bold())
                        Label(VenueDetails.city + " · " + VenueDetails.hours, systemImage: "clock")
                            .font(.subheadline).foregroundColor(.guestMuted)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote).foregroundColor(.guestMuted)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 18).contentShape(Rectangle())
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
        }
        .padding(.horizontal, 18).padding(.bottom, 4)
        .guestPanel(.guestSurface, radius: 18)
    }

    private func row(_ title: String, icon: String, height: CGFloat) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundColor(.guestAccent).frame(width: 22).accessibilityHidden(true)
            Text(title).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right").font(.footnote).foregroundColor(.guestMuted).accessibilityHidden(true)
        }
        .font(.body.weight(.medium))
        .padding(.vertical, 8).frame(minHeight: height).contentShape(Rectangle())
    }
}
