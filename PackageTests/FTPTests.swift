#if os(macOS)
import XCTest
import DownloadPCore

final class FTPTests: XCTestCase {
    func testFTPBytesFailureAndDestinationProtection() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:root) }
        let portFile = root.appendingPathComponent("port")
        let fixture = try XCTUnwrap(Bundle.module.url(forResource:"ftp_origin",withExtension:"py",subdirectory:"Fixtures"))
        let process = Process()
        process.executableURL = URL(fileURLWithPath:"/usr/bin/env")
        process.arguments = ["python3",fixture.path,portFile.path]
        try process.run()
        defer { process.terminate();process.waitUntilExit() }
        let deadline = Date().addingTimeInterval(10)
        while !fm.fileExists(atPath:portFile.path),process.isRunning,Date()<deadline { Thread.sleep(forTimeInterval:0.05) }
        let port = try String(contentsOf:portFile,encoding:.utf8)
        let url = try XCTUnwrap(URL(string:"ftp://127.0.0.1:"+port+"/file.bin"))
        let dest = root.appendingPathComponent("download")
        try FTPTransfer.download(url,to:dest,user:"test",password:"testpass")
        let expected = Data((0..<(256*300)).map { UInt8(truncatingIfNeeded:$0) })
        XCTAssertEqual(try Data(contentsOf:dest),expected)
        XCTAssertThrowsError(try FTPTransfer.download(url,to:dest,user:"test",password:"testpass"))
        XCTAssertEqual(try Data(contentsOf:dest),expected)
        let bad = root.appendingPathComponent("missing")
        let missing = url.deletingLastPathComponent().appendingPathComponent("absent.bin")
        XCTAssertThrowsError(try FTPTransfer.download(missing,to:bad,user:"test",password:"testpass"))
        XCTAssertFalse(fm.fileExists(atPath:bad.path))
    }
}
#endif
