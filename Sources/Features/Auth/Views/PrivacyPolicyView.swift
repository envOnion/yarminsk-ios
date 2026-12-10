import SwiftUI

public struct PrivacyPolicyView: View {
    @Environment(\.dismiss) private var dismiss
    private let document: PolicyDocument

    public init(document: PolicyDocument = .privacy) {
        self.document = document
    }

    public var body: some View {
        NavigationStack {
            PolicyPage(document: document, onClose: { dismiss() })
        }
        .preferredColorScheme(.dark)
    }
}

private struct PolicyPage: View {
    let document: PolicyDocument
    let onClose: () -> Void
    private let policy: VenuePrivacyPolicy?

    init(document: PolicyDocument, onClose: @escaping () -> Void) {
        self.document = document
        self.onClose = onClose
        self.policy = try? document.load()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(document.title)
                    .font(.yarHeadline3)
                    .accessibilityIdentifier("policy.\(document.rawValue).title")
                if let policy {
                    Text(policy.effectiveDate)
                        .font(.yarBodyXSRegular)
                        .foregroundColor(.yarSubject40)
                    ForEach(Array(policy.sections.enumerated()), id: \.offset) { _, section in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(section.title)
                                .font(.yarBodyMBold)
                                .foregroundColor(.yarSecondary)
                            Text(verbatim: section.text)
                                .font(.yarBodySRegular)
                                .foregroundColor(.yarSubject20)
                                .lineSpacing(5)
                                .textSelection(.enabled)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    Text("Не удалось открыть документ. Обратитесь к хостесу: \(VenueDetails.phone)")
                        .font(.yarBodySRegular)
                }
                Divider().overlay(Color.yarSubject80)
                NavigationLink {
                    PolicyPage(document: document.relatedDocument, onClose: onClose)
                } label: {
                    Text(document.relatedDocument.title)
                        .underline().frame(minHeight: 44)
                }
                .accessibilityIdentifier("policy.\(document.relatedDocument.rawValue).related")
                Link("Написать оператору", destination: URL(string: "mailto:kalyannaviesd@gmail.com")!)
                    .frame(minHeight: 44)
            }
            .padding(.vertical, 24).guestColumn()
        }
        .background(Color.yarSubject95)
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Готово", action: onClose)
                    .accessibilityIdentifier("policy.close")
            }
        }
    }
}
