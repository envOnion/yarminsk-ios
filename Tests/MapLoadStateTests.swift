import XCTest
@testable import YarMinsk

final class MapLoadStateTests: XCTestCase {
    func testFailureCanRetryAndLatePreviousSuccessIsIgnored() {
        var state = MapLoadState()
        let initial = state.begin()
        XCTAssertEqual(state.phase, .loading)
        XCTAssertTrue(state.fail(initial))
        XCTAssertEqual(state.phase, .failed)

        let retry = state.begin()
        XCTAssertNotEqual(initial, retry)
        XCTAssertFalse(state.finish(initial))
        XCTAssertFalse(state.fail(initial))
        XCTAssertEqual(state.phase, .loading)
        XCTAssertTrue(state.finish(retry))
        XCTAssertEqual(state.phase, .loaded)
    }

    func testTimeoutIsTerminalUntilAnExplicitNewAttempt() {
        var state = MapLoadState()
        let timedOut = state.begin()
        XCTAssertTrue(state.fail(timedOut))
        XCTAssertFalse(state.finish(timedOut))
        XCTAssertEqual(state.phase, .failed)
        XCTAssertNil(state.attemptID)

        let reconnected = state.begin()
        XCTAssertTrue(state.finish(reconnected))
        XCTAssertFalse(state.fail(reconnected))
        XCTAssertEqual(state.phase, .loaded)
    }

    func testTearingDownIgnoresCallbacksAndAllowsNewLifecycle() {
        var state = MapLoadState()
        let removed = state.begin()
        state.cancel()
        XCTAssertEqual(state.phase, .idle)
        XCTAssertFalse(state.finish(removed))
        XCTAssertFalse(state.fail(removed))
        XCTAssertNil(state.attemptID)

        let replacement = state.begin()
        XCTAssertTrue(state.finish(replacement))
        XCTAssertEqual(state.phase, .loaded)
    }
}
