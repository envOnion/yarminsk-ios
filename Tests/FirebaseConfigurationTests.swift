import XCTest
@testable import YarMinsk

final class FirebaseConfigurationTests: XCTestCase {
    func testShippingConfigurationCanLoadForThisApp() throws {
        let options = try XCTUnwrap(FirebaseConfiguration.loadOptions(
            at: Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist"),
            bundleIdentifier: Bundle.main.bundleIdentifier
        ))
        XCTAssertEqual(options.bundleID, "by.yarminsk.app")
        XCTAssertEqual(options.projectID, "yarkalyan-6bbef")
    }

    func testMissingConfigurationDoesNotProduceOptions() {
        XCTAssertNil(FirebaseConfiguration.loadOptions(at: nil, bundleIdentifier: "by.yarminsk.app"))
        XCTAssertNil(FirebaseConfiguration.loadOptions(
            at: URL(fileURLWithPath: "/missing/GoogleService-Info.plist"),
            bundleIdentifier: "by.yarminsk.app"
        ))
    }

    func testMalformedAndIncompleteConfigurationAreRejected() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".plist")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("invalid plist".utf8).write(to: url)
        XCTAssertNil(FirebaseConfiguration.loadOptions(at: url, bundleIdentifier: "by.yarminsk.app"))
        try PropertyListSerialization.data(fromPropertyList: ["BUNDLE_ID": "by.yarminsk.app"], format: .xml, options: 0).write(to: url)
        XCTAssertNil(FirebaseConfiguration.loadOptions(at: url, bundleIdentifier: "by.yarminsk.app"))
    }

    func testConfigurationForAnotherBundleIsRejected() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist"))
        XCTAssertNil(FirebaseConfiguration.loadOptions(at: url, bundleIdentifier: "by.another.app"))
        XCTAssertNil(FirebaseConfiguration.loadOptions(at: url, bundleIdentifier: nil))
    }
}
