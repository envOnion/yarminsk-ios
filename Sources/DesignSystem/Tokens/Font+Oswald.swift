import SwiftUI

public extension Font {
    enum OswaldWeight: String {
        case extraLight = "Oswald-ExtraLight"
        case light = "Oswald-Light"
        case regular = "Oswald-Regular"
        case medium = "Oswald-Medium"
        case semiBold = "Oswald-SemiBold"
        case bold = "Oswald-Bold"
    }

    static func oswald(_ weight: OswaldWeight = .regular, size: CGFloat) -> Font {
        return .custom(weight.rawValue, size: size)
    }

    // Display faces stay with short headings. Body roles follow the system text size.
    static let yarHeadline1 = Font.oswald(.semiBold, size: 64)
    static let yarHeadline2 = Font.oswald(.semiBold, size: 48)
    static let yarHeadline3 = Font.custom(OswaldWeight.regular.rawValue, size: 32, relativeTo: .title)
    static let yarHeadline4 = Font.custom(OswaldWeight.semiBold.rawValue, size: 20, relativeTo: .headline)

    static let yarBodyLBold = Font.title2.bold()
    static let yarBodyLMedium = Font.title2.weight(.medium)
    static let yarBodyLRegular = Font.title2

    static let yarBodyMBold = Font.title3.bold()
    static let yarBodyMMedium = Font.title3.weight(.medium)
    static let yarBodyMRegular = Font.title3

    static let yarBodySBold = Font.body.bold()
    static let yarBodySMedium = Font.body.weight(.medium)
    static let yarBodySRegular = Font.body

    static let yarBodyXSBold = Font.footnote.bold()
    static let yarBodyXSMedium = Font.footnote.weight(.medium)
    static let yarBodyXSRegular = Font.footnote
}

public extension Font {
    static let yarGuestTitle = Font.custom(OswaldWeight.semiBold.rawValue, size: 32, relativeTo: .largeTitle)
    static let yarSection = Font.custom(OswaldWeight.medium.rawValue, size: 23, relativeTo: .title2)
}
