import Foundation
import XCTest
import DownloadPCore

final class DiagnosticTests: XCTestCase {
    func testUnderlyingCodeSurvivesWithoutLeakingUntrustedFields() throws {
        let token = "secret-session-value"
        let cause = NSError(domain:token,code:42,userInfo:[NSLocalizedDescriptionKey:token])
        let failure = NSError(domain:NSURLErrorDomain,code:-1001,userInfo:[
            NSUnderlyingErrorKey:cause, NSURLErrorFailingURLStringErrorKey:"https://origin.invalid/?token="+token,
            "Authorization":"Bearer "+token, "Cookie":token
        ])
        let item = TransferDiagnostic(jobID:UUID(),event:.failed,error:failure)
        let bytes = try JSONEncoder().encode(item)
        XCTAssertFalse(String(decoding:bytes,as:UTF8.self).contains(token))
        XCTAssertEqual(item.errorDomain,NSURLErrorDomain)
        XCTAssertEqual(item.errorCode,-1001)
        XCTAssertEqual(item.underlyingDomain,"Application")
        XCTAssertEqual(item.underlyingCode,42)
        XCTAssertEqual(try JSONDecoder().decode(TransferDiagnostic.self,from:bytes),item)
    }

    func testNormalEventsHaveNoErrorFields() {
        let item = TransferDiagnostic(jobID:UUID(),event:.completed)
        XCTAssertNil(item.errorCode)
        XCTAssertNil(item.underlyingDomain)
    }
}
