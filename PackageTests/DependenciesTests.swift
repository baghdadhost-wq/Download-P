import XCTest
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import DownloadPCore
import DownloadPClient

final class DependenciesTests: XCTestCase {
    func testStorageKeepsHistoricalLocations() throws {
        let home = URL(fileURLWithPath: "/sandbox")
        let paths = try TransferDirectories(applicationSupport:home.appendingPathComponent("Library/Application Support"), documents:home.appendingPathComponent("Documents"))
        XCTAssertEqual(paths.parts.path, "/sandbox/Library/Application Support/Transfers")
        XCTAssertEqual(paths.downloads.path, "/sandbox/Documents")
    }

    func testRejectsRemoteOrOverlappingStorage() {
        let root = URL(fileURLWithPath: "/sandbox")
        XCTAssertThrowsError(try TransferDirectories(applicationSupport:root, documents:root))
        XCTAssertThrowsError(try TransferDirectories(applicationSupport:root, documents:root.appendingPathComponent("Transfers/child")))
        XCTAssertThrowsError(try TransferDirectories(applicationSupport:URL(string:"https://example.org")!, documents:root))
    }

    func testInjectedSessionHandlesRESTRequest() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [JobsProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let client = try DownloadPClient(origin:URL(string:"https://test.invalid")!,token:"test-value",session:session)
        let jobs = try await client.jobs()
        XCTAssertEqual(jobs.first?.name, "sample")
        XCTAssertEqual(jobs.first?.bytes, 7)
    }
}

private final class JobsProtocol: URLProtocol {
    override class func canInit(with request:URLRequest)->Bool { true }
    override class func canonicalRequest(for request:URLRequest)->URLRequest { request }
    override func startLoading() {
        guard let url = request.url, url.path == "/jobs", request.value(forHTTPHeaderField:"Authorization") == "Bearer test-value" else {
            client?.urlProtocol(self,didFailWithError:URLError(.badURL)); return
        }
        let response = HTTPURLResponse(url:url,statusCode:200,httpVersion:"HTTP/1.1",headerFields:nil)!
        client?.urlProtocol(self,didReceive:response,cacheStoragePolicy:.notAllowed)
        client?.urlProtocol(self,didLoad:Data(#"[{"id":"99ACBEB1-BF9E-4A62-AAD6-A8F1754E1FCA","name":"sample","state":"running","bytes":7,"total":10}]"#.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
