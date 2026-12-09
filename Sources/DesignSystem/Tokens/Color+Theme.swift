import SwiftUI

public extension Color {
    // Basic Subject Colors
    static let yarSubject00 = Color(red: 1.0, green: 1.0, blue: 1.0)
    static let yarSubject02 = Color(red: 250/255, green: 250/255, blue: 250/255)
    static let yarSubject05 = Color(red: 240/255, green: 242/255, blue: 242/255)
    static let yarSubject10 = Color(red: 230/255, green: 230/255, blue: 230/255)
    static let yarSubject20 = Color(red: 200/255, green: 204/255, blue: 204/255)
    static let yarSubject30 = Color(red: 171/255, green: 171/255, blue: 171/255)
    static let yarSubject40 = Color.guestMuted
    static let yarSubject50 = Color.guestMuted
    static let yarSubject60 = Color(red: 102/255, green: 102/255, blue: 102/255)
    static let yarSubject80 = Color.guestRaised
    static let yarSubject90 = Color.guestSurface
    static let yarSubject95 = Color.guestBackground
    static let yarSubject100 = Color(red: 0.0, green: 0.0, blue: 0.0)

    // Brand accent colors
    static let yarSecondary = Color.guestAccent
    static let yarError = Color(red: 1, green: 0.53, blue: 0.52)
    static let yarSuccess = Color(red: 5/255, green: 232/255, blue: 118/255)
    static let yarWarning = Color(red: 248/255, green: 223/255, blue: 0/255)
}

public extension LinearGradient {
    static let yarPrimaryGradient = LinearGradient(
        colors: [Color(red: 49/255, green: 127/255, blue: 83/255), Color(red: 51/255, green: 121/255, blue: 43/255)],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let yarCardBackgroundGradient = LinearGradient(
        colors: [
            Color(red: 26/255, green: 26/255, blue: 26/255),
            Color(red: 43/255, green: 43/255, blue: 43/255),
            Color(red: 58/255, green: 58/255, blue: 58/255)
        ],
        startPoint: .topTrailing,
        endPoint: .center
    )

    static let yarSilverGradient = LinearGradient(
        colors: [
            Color(red: 207/255, green: 216/255, blue: 220/255),
            Color(red: 176/255, green: 190/255, blue: 197/255),
            Color(red: 236/255, green: 239/255, blue: 241/255)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let yarGoldGradient = LinearGradient(
        colors: [
            Color(red: 255/255, green: 215/255, blue: 0/255),
            Color(red: 255/255, green: 165/255, blue: 0/255),
            Color(red: 255/255, green: 236/255, blue: 139/255)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let yarPlatinumGradient = LinearGradient(
        colors: [
            Color(red: 240/255, green: 248/255, blue: 255/255),
            Color(red: 217/255, green: 228/255, blue: 236/255),
            Color(red: 176/255, green: 196/255, blue: 222/255),
            Color(red: 220/255, green: 220/255, blue: 220/255)
        ],
        startPoint: .topTrailing,
        endPoint: .bottomLeading
    )
}

// Published home page neutrals and menu green. QR and tier colours are independent.
extension Color {
    static let guestBackground = guestRGB(0x101010)
    static let guestSurface = guestRGB(0x191B19)
    static let guestRaised = guestRGB(0x212820)
    static let guestText = guestRGB(0xFBF6ED)
    static let guestDescription = guestRGB(0xD9E3DC)
    static let guestMuted = guestRGB(0xC6C9C4)
    static let guestAccent = guestRGB(0x7BC894)
    static let guestActive = guestRGB(0x244B35)
    static let guestOutline = guestRGB(0x729A80)
    static let guestLine = guestRGB(0x39453B)

    static let passGreen = guestRGB(0x193D2B)
    static let passSage = guestRGB(0xA3B8AC)
    static let passSageHighContrast = guestRGB(0xD3DFD7)

    private static func guestRGB(_ rgb: UInt32) -> Color {
        Color(.sRGB, red: Double(rgb >> 16) / 255,
              green: Double((rgb >> 8) & 255) / 255,
              blue: Double(rgb & 255) / 255, opacity: 1)
    }
}

extension View {
    func yarInputSurface(focused: Bool, invalid: Bool) -> some View {
        let border: Color = invalid ? .yarError : (focused ? .guestAccent : .guestOutline)
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return padding(.horizontal, 14).padding(.vertical, 4)
            .background(Color.guestSurface, in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: focused || invalid ? 2 : 1).allowsHitTesting(false))
    }

    func yarPassSurface() -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return background(LinearGradient(colors: [.passGreen, .guestSurface],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.guestOutline.opacity(0.75)).allowsHitTesting(false))
    }

    func guestPanel(_ fill: Color, border: Color = .guestLine, radius: CGFloat = 12) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(fill, in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: 1).allowsHitTesting(false))
    }
}
