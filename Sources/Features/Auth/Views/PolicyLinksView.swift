import SwiftUI

/// Independent, offline policy pages shared by guest and account screens.
public struct PolicyLinksView: View {
    @State private var selectedDocument: PolicyDocument?
    private let alignment: HorizontalAlignment

    public init(alignment: HorizontalAlignment = .center) {
        self.alignment = alignment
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
        .font(.yarBodyXSRegular)
        .foregroundColor(.yarSubject40)
        .buttonStyle(.plain)
        .sheet(item: $selectedDocument) { document in
            PrivacyPolicyView(document: document)
        }
    }
}
