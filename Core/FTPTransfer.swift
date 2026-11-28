#if canImport(CFNetwork)
import Foundation
import CFNetwork

/// A foreground FTP transfer. The destination must be a new file in an authorized directory.
public enum FTPTransfer {
    public static func download(_ source: URL, to destination: URL, user: String, password: String) throws {
        guard source.scheme?.lowercased() == "ftp", source.host != nil, destination.isFileURL else {
            throw URLError(.badURL)
        }
        let stream = CFReadStreamCreateWithFTPURL(nil, source as CFURL).takeRetainedValue()
        if !user.isEmpty {
            let userKey = CFStreamPropertyKey(rawValue:kCFStreamPropertyFTPUserName)
            let passwordKey = CFStreamPropertyKey(rawValue:kCFStreamPropertyFTPPassword)
            guard CFReadStreamSetProperty(stream, userKey, user as CFString),
                  CFReadStreamSetProperty(stream, passwordKey, password as CFString) else {
                throw URLError(.userAuthenticationRequired)
            }
        }
        guard CFReadStreamOpen(stream) else { throw URLError(.cannotConnectToHost) }
        defer { CFReadStreamClose(stream) }
        try Data().write(to:destination,options:.withoutOverwriting)
        var complete = false
        defer {
            if !complete { try? FileManager.default.removeItem(at:destination) }
        }
        let output = try FileHandle(forWritingTo:destination)
        defer { try? output.close() }
        var buffer = [UInt8](repeating:0,count:65_536)
        while true {
            let count = CFReadStreamRead(stream,&buffer,65_536)
            if count == 0 { break }
            guard count > 0 else {
                if let error = CFReadStreamCopyError(stream) { throw error }
                throw URLError(.networkConnectionLost)
            }
            try output.write(contentsOf:Data(buffer.prefix(count)))
        }
        try output.synchronize()
        complete = true
    }
}
#endif
