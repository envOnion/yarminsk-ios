import XCTest
import UIKit
import SwiftUI
import Vision
@testable import YarMinsk

final class QRCodeRendererTests: XCTestCase {
    func testExplicitRetryRecoversOnceAndKeepsSuccessfulBitmap() {
        var calls = 0
        let image = UIImage()
        let renderer = QRCodeRenderer { _ in
            calls += 1
            return calls == 1 ? nil : image
        }
        XCTAssertNil(renderer.image(for: "DEMO"))
        XCTAssertNil(renderer.image(for: "DEMO"))
        XCTAssertTrue(renderer.image(for: "DEMO", retryFailure: true) === image)
        XCTAssertTrue(renderer.image(for: "DEMO", retryFailure: true) === image)
        XCTAssertEqual(calls, 2)
    }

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

extension QRCodeRendererTests {
    @MainActor
    func testDisplayedCodeDecodesInBothContrastModes() async throws {
        let payload = "DEMO42"
        let image = try XCTUnwrap(QRCodeRenderer().image(for: payload))
        for color in [Color.passSage, Color.passSageHighContrast] {
            let view = CardCodeBitmap(image: image, size: 190, padding: 14, cornerRadius: 18, boxColor: color)
                .padding(24)
                .background(Color.guestBackground)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3
            let bitmap = try XCTUnwrap(renderer.cgImage)
            let request = VNDetectBarcodesRequest()
            request.symbologies = [.qr]
            try VNImageRequestHandler(cgImage: bitmap, options: [:]).perform([request])
            XCTAssertEqual(request.results?.compactMap(\.payloadStringValue), [payload])
        }
    }
}
