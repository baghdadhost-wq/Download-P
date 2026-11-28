import Foundation

struct InboxItem:Codable {
    var id = UUID()
    var url:URL
}
enum ShareInbox {
    static let group = "group.com.baghdadhost.DownloadP"
    static func folder() throws ->URL {
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:group) else {
            throw NSError(domain:"DownloadP",code:1,userInfo:[NSLocalizedDescriptionKey:"يتطلب ملحق المشاركة صلاحية App Groups للتطبيق والملحق."])
        }
        let dir = root.appendingPathComponent("Inbox")
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true); return dir
    }
    static func submit(_ url:URL)throws {
        let item = InboxItem(url:url)
        try JSONEncoder().encode(item).write(to:try folder().appendingPathComponent(item.id.uuidString+".json"),options:.atomic)
    }
}
