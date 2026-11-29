import Foundation

/// Single-writer snapshot store. Production serializes access on the transfer delegate queue.
public final class ManifestStore<Record: Codable> {
    private struct Snapshot: Codable {
        let version: Int
        let records: [Record]
    }
    private struct Header: Decodable { let version: Int }
    public enum StoreError: Error { case unsupportedVersion(Int), notLoaded }
    private let primary: URL
    private let previous: URL
    private let files: FileManager
    private var loaded = false
    private var primaryIsValid = false

    public init(directory: URL, files: FileManager = .default) {
        primary = directory.appendingPathComponent("jobs.json")
        previous = directory.appendingPathComponent("jobs.previous.json")
        self.files = files
    }

    private func decode(_ data: Data) throws -> [Record] {
        let decoder = JSONDecoder()
        if let header = try? decoder.decode(Header.self, from: data) {
            guard header.version == 1 else { throw StoreError.unsupportedVersion(header.version) }
            return try decoder.decode(Snapshot.self, from: data).records
        }
        // Version zero was an unwrapped JSON array.
        return try decoder.decode([Record].self, from: data)
    }

    public func load() throws -> [Record] {
        loaded = false
        primaryIsValid = false
        let records: [Record]
        if files.fileExists(atPath:primary.path) {
            let data = try Data(contentsOf:primary)
            do {
                records = try decode(data)
                primaryIsValid = true
            } catch let error as StoreError {
                throw error
            } catch {
                guard files.fileExists(atPath:previous.path) else { throw error }
                records = try decode(Data(contentsOf:previous))
            }
        } else if files.fileExists(atPath:previous.path) {
            records = try decode(Data(contentsOf:previous))
        } else { records = [] }
        loaded = true
        return records
    }

    public func save(_ records: [Record]) throws {
        guard loaded else { throw StoreError.notLoaded }
        let data = try JSONEncoder().encode(Snapshot(version:1,records:records))
        if primaryIsValid {
            let good = try Data(contentsOf:primary)
            try good.write(to:previous,options:.atomic)
        }
        try data.write(to:primary,options:.atomic)
        primaryIsValid = true
    }
}
