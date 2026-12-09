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
    @State private var document: PolicyDocument?

    var body: some View {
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
            .font(.footnote.weight(.medium)).foregroundColor(.guestMuted)
            .frame(minHeight: 44).padding(.horizontal, 12).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .accessibilityHint("Политика приватности и политика конфиденциальности")
        .sheet(item: $document) { PrivacyPolicyView(document: $0) }
    }
}
