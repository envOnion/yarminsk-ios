import SwiftUI

/// Independent, offline policy pages shared by guest and account screens.
public struct PolicyLinksView: View {
    @State private var selectedDocument: PolicyDocument?
    private let alignment: HorizontalAlignment
    private let font: Font
    private let color: Color

    public init(alignment: HorizontalAlignment = .center, font: Font = .yarBodyXSRegular, color: Color = .yarSubject40) {
        self.alignment = alignment
        self.font = font
        self.color = color
    }

    public var body: some View {
        VStack(alignment: alignment, spacing: 4) {
            ForEach(PolicyDocument.allCases) { document in
                Button {
                    selectedDocument = document
                } label: {
                    Text(document.title)
                        .underline()
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 10)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("policy.\(document.rawValue).open")
            }
        }
        .font(font)
        .foregroundColor(color)
        .buttonStyle(.plain)
        .sheet(item: $selectedDocument) { document in
            PrivacyPolicyView(document: document)
        }
    }
}
