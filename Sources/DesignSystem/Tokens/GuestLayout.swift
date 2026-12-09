import SwiftUI

/// The usable width comes from the tab container, including in Split View.
enum GuestLayout {
    static let columnWidth: CGFloat = 560
    static let panelInset: CGFloat = 18
    static let leadingIcon: CGFloat = 22
    static let trailingIcon: CGFloat = 30

    static func margin(width: CGFloat) -> CGFloat { width < 350 ? 16 : 20 }

    static func room(height: CGFloat) -> CGFloat {
        min(1, max(0, (height - 480) / 320))
    }

    // The supplied artwork has transparent space above and below the visible mark.
    static func emblemHeight(in size: CGSize) -> CGFloat {
        let room = room(height: size.height)
        return min(size.width * 0.21, 54 + 20 * room)
    }
}

private struct GuestMarginKey: EnvironmentKey {
    static let defaultValue: CGFloat = 20
}

extension EnvironmentValues {
    var guestMargin: CGFloat {
        get { self[GuestMarginKey.self] }
        set { self[GuestMarginKey.self] = newValue }
    }
}

private struct GuestColumn: ViewModifier {
    @Environment(\.guestMargin) private var margin
    let inset: Bool

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: GuestLayout.columnWidth, alignment: .leading)
            .padding(.horizontal, inset ? margin : 0)
            .frame(maxWidth: .infinity)
    }
}

extension View {
    /// Set inset to false when the parent already supplies the page margins.
    func guestColumn(inset: Bool = true) -> some View {
        modifier(GuestColumn(inset: inset))
    }
}

/// The menu shares the logo row without affecting the centre of the artwork.
/// Keep the two accessibility elements separate so the menu is reachable.
struct GuestBrandHeader: View {
    let size: CGSize
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let compact = typeSize.isAccessibilitySize
        let room = compact ? 0 : GuestLayout.room(height: size.height)
        let extra = compact ? 0 : max(0, size.height - 760) * 0.42
        ZStack(alignment: .trailing) {
            YarLogoEmblem(height: compact ? 54 : GuestLayout.emblemHeight(in: size))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Яр Минск")
                .accessibilityIdentifier("guest.emblem")
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity)
            PolicyMenu()
        }
        // Keep both primary actions stationary when a selection appears below them.
        .padding(.top, 12 + 82 * room + extra)
        .padding(.bottom, 10 + 42 * room)
    }
}
