import XCTest
import DownloadPCore

final class RangePlannerTests: XCTestCase {
    func testEveryLaneCountCoversFileAfterOutOfOrderCompletionAndCancellation() throws {
        for lanes in 1...32 {
            let total: Int64 = 19_000_019
            var cursor: Int64 = 0
            var active = [Piece]()
            var finished = [Piece]()
            while cursor < total || !active.isEmpty {
                while active.count < lanes, let next = RangePlanner.next(cursor: cursor,total: total,lanes: lanes,budget: 900_000) {
                    active.append(next)
                    cursor = next.end + 1
                }
                let index = finished.count.isMultiple(of: 2) ? active.count - 1 : 0
                var piece = active.remove(at: index)
                let old = piece.invalidateLease()
                XCTAssertNotEqual(piece.id, old)
                XCTAssertFalse(active.contains { $0.id == old })
                piece.complete = true
                finished.append(piece)
            }
            XCTAssertTrue(RangePlanner.completeCoverage(finished,total: total))
        }
    }
    func testRejectsGapsOverlapsAndUnfinishedPieces() {
        func done(_ start: Int64,_ end: Int64)->Piece {
            var p = Piece(start:start,end:end); p.complete = true; return p
        }
        XCTAssertTrue(RangePlanner.completeCoverage([done(0,-1)],total:0))
        XCTAssertFalse(RangePlanner.completeCoverage([],total:0))
        XCTAssertFalse(RangePlanner.completeCoverage([done(0,1),done(1,2)],total:4))
        XCTAssertFalse(RangePlanner.completeCoverage([done(0,1),done(3,4)],total:5))
        XCTAssertFalse(RangePlanner.completeCoverage([Piece(start:0,end:1)],total:2))
        XCTAssertFalse(RangePlanner.completeCoverage([done(0,Int64.max)],total:Int64.max))
    }
    func testLimitsAndEndOfAddressSpace() {
        XCTAssertNil(RangePlanner.next(cursor:0,total:1,lanes:0,budget:0))
        XCTAssertNil(RangePlanner.next(cursor:0,total:1,lanes:33,budget:0))
        XCTAssertNil(RangePlanner.next(cursor:0,total:0,lanes:1,budget:0))
        XCTAssertEqual(RangePlanner.next(cursor:.max-1,total:.max,lanes:32,budget:0)?.end, .max-1)
    }
}

extension RangePlannerTests {
    func testBackgroundBatchIsCompleteBeforeAnyResponse() {
        for total in [Int64(1),1_048_575,16_777_217,Int64.max] {
            for lanes in 1...32 {
                var pieces = RangePlanner.backgroundBatch(total:total,lanes:lanes)
                XCTAssertTrue((1...lanes).contains(pieces.count))
                for i in pieces.indices { pieces[i].complete = true }
                XCTAssertTrue(RangePlanner.completeCoverage(pieces,total:total))
            }
        }
        XCTAssertEqual(RangePlanner.backgroundBatch(total:16_777_216,lanes:4).count,4)
        XCTAssertTrue(RangePlanner.backgroundBatch(total:0,lanes:4).isEmpty)
        XCTAssertTrue(RangePlanner.backgroundBatch(total:1,lanes:33).isEmpty)
    }
}
