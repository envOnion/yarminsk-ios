import Foundation

enum MapLoadPhase: Equatable {
    case idle, loading, loaded, failed
}

/// An attempt must still be active before a navigation callback can change UI.
struct MapLoadState {
    private(set) var phase: MapLoadPhase = .idle
    private(set) var attemptID: UUID?

    mutating func begin() -> UUID {
        let id = UUID()
        attemptID = id
        phase = .loading
        return id
    }

    @discardableResult
    mutating func finish(_ id: UUID) -> Bool {
        resolve(id, phase: .loaded)
    }

    @discardableResult
    mutating func fail(_ id: UUID) -> Bool {
        resolve(id, phase: .failed)
    }

    mutating func cancel() {
        attemptID = nil
        phase = .idle
    }

    private mutating func resolve(_ id: UUID, phase: MapLoadPhase) -> Bool {
        guard attemptID == id, self.phase == .loading else { return false }
        self.phase = phase
        attemptID = nil
        return true
    }
}
