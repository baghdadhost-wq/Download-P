import Foundation

/// Export only application-owned identifiers and numeric error codes. Neither NSError descriptions
/// nor arbitrary userInfo fields are appropriate for a log: both can contain signed request URLs.
public struct TransferDiagnostic: Codable, Equatable {
    public enum Event: String, Codable { case queued, paused, resumed, failed, completed }
    public let jobID: UUID
    public let event: Event
    public let errorDomain: String?
    public let errorCode: Int?
    public let underlyingDomain: String?
    public let underlyingCode: Int?

    public init(jobID: UUID, event: Event, error: NSError? = nil) {
        self.jobID = jobID
        self.event = event
        errorDomain = error.map { Self.safeDomain($0.domain) }
        errorCode = error?.code
        let cause = error?.userInfo[NSUnderlyingErrorKey] as? NSError
        underlyingDomain = cause.map { Self.safeDomain($0.domain) }
        underlyingCode = cause?.code
    }

    private static func safeDomain(_ domain: String) -> String {
        switch domain {
        case NSURLErrorDomain, NSPOSIXErrorDomain, NSCocoaErrorDomain, "kCFErrorDomainCFNetwork", "NSOSStatusErrorDomain":
            return domain
        default: return "Application"
        }
    }
}
