import Foundation
import FirebaseCore

enum FirebaseConfiguration {
    /// Reject a broken bundle before initializing Firebase or any account services.
    static func loadOptions(at url: URL?, bundleIdentifier: String?) -> FirebaseOptions? {
        guard let url, let bundleIdentifier,
              let data = try? Data(contentsOf: url),
              let values = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }

        let requiredKeys = ["GOOGLE_APP_ID", "GCM_SENDER_ID", "API_KEY", "PROJECT_ID", "BUNDLE_ID", "DATABASE_URL"]
        guard requiredKeys.allSatisfy({ key in
            guard let value = values[key] as? String else { return false }
            return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }),
        values["BUNDLE_ID"] as? String == bundleIdentifier,
        let appID = values["GOOGLE_APP_ID"] as? String,
        appID.range(of: "^1:[0-9]+:ios:[a-fA-F0-9]+$", options: .regularExpression) != nil,
        let databaseURL = values["DATABASE_URL"] as? String,
        let endpoint = URL(string: databaseURL), endpoint.scheme == "https", endpoint.host != nil
        else { return nil }

        return FirebaseOptions(contentsOfFile: url.path)
    }
}
