import XCTest
import UIKit
@testable import YarMinsk

final class QRCodeRendererTests: XCTestCase {
    func testRepeatedPayloadReusesBitmapAcrossViewInstances() {
        var generations = 0
        let bitmap = UIImage()
        let renderer = QRCodeRenderer { _ in
            generations += 1
            return bitmap
        }
        let initial = renderer.image(for: "LOYALTY-42")
        let repeated = renderer.image(for: "LOYALTY-42")
        XCTAssertTrue(initial === bitmap)
        XCTAssertTrue(repeated === initial)
        XCTAssertEqual(generations, 1)
        _ = renderer.image(for: "LOYALTY-43")
        XCTAssertEqual(generations, 2)
    }

    func testConcurrentRequestsGenerateOneBitmap() {
        var generations = 0
        let renderer = QRCodeRenderer { _ in
            generations += 1
            return UIImage()
        }
        DispatchQueue.concurrentPerform(iterations: 16) { _ in
            _ = renderer.image(for: "SAME-CARD")
        }
        XCTAssertEqual(generations, 1)
    }

    func testFailedGenerationIsCachedWithoutRepeatedWork() {
        var generations = 0
        let renderer = QRCodeRenderer { _ in
            generations += 1
            return nil
        }
        XCTAssertNil(renderer.image(for: "UNRENDERABLE"))
        XCTAssertNil(renderer.image(for: "UNRENDERABLE"))
        XCTAssertEqual(generations, 1)
    }

    func testEmptyWhitespaceAndOversizedPayloadsDoNotReachGenerator() {
        var generations = 0
        let renderer = QRCodeRenderer { _ in
            generations += 1
            return UIImage()
        }
        for payload in ["", " \n\t", String(repeating: "X", count: QRCodeRenderer.maximumPayloadBytes + 1), String(repeating: "Я", count: QRCodeRenderer.maximumPayloadBytes)] {
            XCTAssertNil(renderer.image(for: payload))
        }
        XCTAssertEqual(generations, 0)
    }

    func testCoreImageRendererProducesAndReusesUnicodeBitmap() throws {
        let renderer = QRCodeRenderer()
        let initial = try XCTUnwrap(renderer.image(for: "ЯР-ГОСТЬ-42"))
        let pixels = try XCTUnwrap(initial.cgImage)
        XCTAssertGreaterThan(pixels.width, 0)
        XCTAssertEqual(pixels.width, pixels.height)
        XCTAssertTrue(renderer.image(for: "ЯР-ГОСТЬ-42") === initial)
    }
}
