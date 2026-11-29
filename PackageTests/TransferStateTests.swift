import Foundation
import XCTest
import DownloadPCore

final class TransferStateTests: XCTestCase {
    func testAllTwentyFiveTransitions() {
        let allowed: [TransferState: Set<TransferState>] = [
            .queued: [.running,.paused], .running: [.paused,.done,.failed],
            .paused: [.queued], .failed: [.queued], .done: []
        ]
        for source in TransferState.allCases {
            for target in TransferState.allCases {
                var state = source
                let legal = allowed[source]!.contains(target)
                XCTAssertEqual(state.move(to:target),legal)
                XCTAssertEqual(state,legal ? target : source)
            }
        }
    }
    func testPersistedNamesAndUnknownInput() throws {
        for name in ["queued","running","paused","failed","done"] {
            let json = Data(("\""+name+"\"").utf8)
            let state = try JSONDecoder().decode(TransferState.self,from:json)
            XCTAssertEqual(try JSONEncoder().encode(state),json)
        }
        XCTAssertThrowsError(try JSONDecoder().decode(TransferState.self,from:Data("\"unknown\"".utf8)))
    }
}
