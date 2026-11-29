import Foundation
import XCTest
import DownloadPCore

final class ManifestTests: XCTestCase {
    private var dir: URL!
    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at:dir) }
    private var primary: URL { dir.appendingPathComponent("jobs.json") }
    private var backup: URL { dir.appendingPathComponent("jobs.previous.json") }

    func testLegacyMigrationKeepsOriginalAndRestoresPreviousGoodGeneration() throws {
        let original = Data("[1,2]".utf8)
        try original.write(to:primary)
        let store = ManifestStore<Int>(directory:dir)
        XCTAssertEqual(try store.load(),[1,2])
        try store.save([1,2,3])
        XCTAssertEqual(try Data(contentsOf:backup),original)
        XCTAssertEqual(try ManifestStore<Int>(directory:dir).load(),[1,2,3])
        try Data("{broken".utf8).write(to:primary)
        let recovery = ManifestStore<Int>(directory:dir)
        XCTAssertEqual(try recovery.load(),[1,2])
        try recovery.save([4])
        XCTAssertEqual(try Data(contentsOf:backup),original)
        XCTAssertEqual(try ManifestStore<Int>(directory:dir).load(),[4])
    }

    func testUnknownVersionAndCorruptOnlyCopyCannotBeOverwritten() throws {
        for text in [#"{"version":2,"records":[]}"#, "broken"] {
            let data = Data(text.utf8)
            try data.write(to:primary)
            let store = ManifestStore<Int>(directory:dir)
            XCTAssertThrowsError(try store.load())
            XCTAssertThrowsError(try store.save([]))
            XCTAssertEqual(try Data(contentsOf:primary),data)
        }
        try Data("[]".utf8).write(to:backup)
        try Data(#"{"version":9}"#.utf8).write(to:primary)
        XCTAssertThrowsError(try ManifestStore<Int>(directory:dir).load())
    }

    func testFreshEmptyAndMissingPrimary() throws {
        let fresh = ManifestStore<Int>(directory:dir)
        XCTAssertThrowsError(try fresh.save([]))
        XCTAssertEqual(try fresh.load(),[])
        try fresh.save([42]); try fresh.save([])
        try FileManager.default.removeItem(at:primary)
        XCTAssertEqual(try ManifestStore<Int>(directory:dir).load(),[42])
    }
}
