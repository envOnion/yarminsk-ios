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

struct PolicyMenu: View {
    private let targetSize: CGFloat = 44
    @State private var document: PolicyDocument?

    var body: some View {
        Menu {
            ForEach(PolicyDocument.allCases) { policy in
                Button(policy.title) { document = policy }
                    .accessibilityIdentifier("policy.\(policy.rawValue).open")
            }
        } label: {
            Image(systemName: "doc.text")
                .font(.system(size: 19, weight: .regular))
                .foregroundColor(.guestMuted)
                .frame(width: targetSize, height: targetSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .accessibilityLabel("Документы")
        .accessibilityIdentifier("guest.documents")
        .accessibilityHint("Политика приватности и политика конфиденциальности")
        .sheet(item: $document) { PrivacyPolicyView(document: $0) }
        // Align the centre of the 44 pt target with the arrows in the contact rows.
        .padding(.trailing, GuestLayout.panelInset + (GuestLayout.trailingIcon - targetSize) / 2)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.vertical, 4)
    }
}
