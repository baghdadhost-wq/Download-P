import Foundation

/// Keeps the persistent part store separate from user-visible downloads.
public struct TransferDirectories {
    public let parts: URL
    public let downloads: URL

    public init(applicationSupport: URL, documents: URL) throws {
        guard applicationSupport.isFileURL, documents.isFileURL else {
            throw CocoaError(.fileWriteUnsupportedScheme)
        }
        let parts = applicationSupport.appendingPathComponent("Transfers", isDirectory: true).standardizedFileURL
        let downloads = documents.standardizedFileURL
        let partPath = parts.pathComponents
        let downloadPath = downloads.pathComponents
        guard !partPath.starts(with: downloadPath), !downloadPath.starts(with: partPath) else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        self.parts = parts
        self.downloads = downloads
    }
}
