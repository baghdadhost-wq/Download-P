import Foundation

/// A durable lease on an inclusive byte interval. Negative ends designate probe/full GETs.
public struct Piece: Codable, Identifiable {
    public var id: UUID
    public var start: Int64
    public var end: Int64
    public var complete: Bool
    public var failures: Int

    public init(start: Int64, end: Int64) {
        self.id = UUID()
        self.start = start
        self.end = end
        self.complete = false
        self.failures = 0
    }

    /// Existing delegate events keep the old ID and can no longer commit the bytes.
    public mutating func invalidateLease() -> UUID {
        let previous = id
        id = UUID()
        return previous
    }
}

public enum RangePlanner {
    /// All ranges can be handed to the system before suspension. No completion callback is
    /// needed to allocate a subsequent wave. Distribute the remainder without rounding overflow.
    public static func backgroundBatch(total: Int64, lanes: Int) -> [Piece] {
        guard total > 0, (1...32).contains(lanes) else { return [] }
        let count = min(Int64(lanes), max(1,total / 1_048_576))
        let quotient = total / count
        let remainder = total % count
        var cursor: Int64 = 0
        return (0..<count).map { index in
            let length = quotient + (index < remainder ? 1 : 0)
            let piece = Piece(start:cursor,end:cursor + (length - 1))
            cursor += length
            return piece
        }
    }

    public static func next(cursor: Int64, total: Int64, lanes: Int, budget: Int64) -> Piece? {
        guard cursor >= 0, total > cursor, (1...32).contains(lanes), budget >= 0 else { return nil }
        let remaining = total - cursor
        let target = max(1_048_576, min(33_554_432, remaining / Int64(lanes * 2)))
        let length = min(remaining, target, budget == 0 ? Int64.max : budget)
        return Piece(start: cursor, end: cursor + (length - 1))
    }

    public static func completeCoverage(_ pieces: [Piece], total: Int64) -> Bool {
        guard total >= 0, !pieces.isEmpty else { return false }
        // A complete zero-byte ordinary GET is represented by [0,-1].
        if total == 0 {
            return pieces.count == 1 && pieces[0].complete && pieces[0].start == 0 && pieces[0].end == -1
        }
        var cursor: Int64 = 0
        for part in pieces.sorted(by: { $0.start < $1.start }) {
            guard part.complete, part.start == cursor, part.end >= part.start, part.end < total else { return false }
            cursor = part.end + 1
        }
        return cursor == total
    }
}
