import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Application bridge for Allinone-iPad and authenticated REST clients.
public struct DownloadPClient {
    public struct Job:Decodable, Identifiable {
        public let id:UUID
        public let name:String
        public let state:String
        public let bytes:Int64
        public let total:Int64
    }
    private let origin:URL
    private let token:String
    private let session: URLSession
    public init(origin:URL,token:String,session:URLSession = .shared)throws {
        guard let host = origin.host,origin.scheme == "https" || (origin.scheme == "http" && ["127.0.0.1","localhost"].contains(host)) else {throw URLError(.secureConnectionFailed)}
        self.origin = origin;self.token = token;self.session = session
    }
    public static func launchURL(for download:URL)->URL? {
        guard ["http","https"].contains(download.scheme ?? ""),download.host != nil else {return nil}
        var parts = URLComponents();parts.scheme = "downloadp";parts.host = "add"
        parts.queryItems = [URLQueryItem(name:"url",value:download.absoluteString)]
        return parts.url
    }
    public func jobs() async throws->[Job] {
        try JSONDecoder().decode([Job].self,from:await request("jobs"))
    }
    public func enqueue(_ url:URL,queue:String = "Main") async throws {
        _ = try await request("jobs",method:"POST",body:JSONEncoder().encode(["url":url.absoluteString,"queue":queue]))
    }
    public func pause(_ id:UUID) async throws { _ = try await request("jobs/"+id.uuidString+"/pause",method:"POST") }
    public func resume(_ id:UUID) async throws { _ = try await request("jobs/"+id.uuidString+"/resume",method:"POST") }
    private func request(_ path:String,method:String = "GET",body:Data? = nil) async throws->Data {
        var request = URLRequest(url:origin.appendingPathComponent(path))
        request.httpMethod = method;request.httpBody = body
        request.setValue("Bearer "+token,forHTTPHeaderField:"Authorization")
        if body != nil {request.setValue("application/json",forHTTPHeaderField:"Content-Type")}
        let (data,response) = try await session.data(for:request)
        guard let http = response as? HTTPURLResponse,(200..<300).contains(http.statusCode) else { throw URLError(.badServerResponse) };return data
    }
}
