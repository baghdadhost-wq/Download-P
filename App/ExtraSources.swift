import SwiftUI
import CFNetwork
import UniformTypeIdentifiers

private func fetchFTP(_ url:URL,to destination:URL,user:String,password:String)throws {
    let stream = CFReadStreamCreateWithFTPURL(nil,url as CFURL).takeRetainedValue()
    if !user.isEmpty {
        let userKey = CFStreamPropertyKey(rawValue:kCFStreamPropertyFTPUserName)
        let passwordKey = CFStreamPropertyKey(rawValue:kCFStreamPropertyFTPPassword)
        guard CFReadStreamSetProperty(stream,userKey,user as CFString),
              CFReadStreamSetProperty(stream,passwordKey,password as CFString) else {
            throw Failure("تعذر إعداد بيانات دخول FTP")
        }
    }
    guard CFReadStreamOpen(stream) else { throw Failure("تعذر فتح FTP") }
    defer {CFReadStreamClose(stream)}
    guard FileManager.default.createFile(atPath:destination.path,contents:nil) else { throw Failure("تعذر إنشاء الملف") }
    let out = try FileHandle(forWritingTo:destination);defer {try? out.close()}
    var buffer = [UInt8](repeating:0,count:65536)
    while true {
        let n = CFReadStreamRead(stream,&buffer,65536)
        if n == 0 { break }
        guard n > 0 else { throw Failure("FTP · "+String(describing:CFReadStreamCopyError(stream))) }
        try out.write(contentsOf:Data(buffer.prefix(n)))
    }
}
struct FTPForm:View {
    @EnvironmentObject var store:Transfers
    @State private var raw = ""
    @State private var user = ""
    @State private var pass = ""
    @State private var status = ""
    @State private var busy = false
    var body:some View {
        Form {
            TextField("ftp://host/file",text:$raw).keyboardType(.URL).textInputAutocapitalization(.never)
            TextField("اسم المستخدم",text:$user).textInputAutocapitalization(.never)
            SecureField("كلمة المرور",text:$pass)
            Button("تنزيل ملف FTP") { Task { await download() } }.disabled(busy)
            if busy { ProgressView() }
            Text(status)
        }.navigationTitle("FTP")
    }
    private func download() async {
        guard let u = URL(string:raw),u.scheme == "ftp",u.host != nil,!["",".","..","/"].contains(u.lastPathComponent) else { status = "تحقق من مسار FTP"; return }
        busy = true;defer { busy = false }
        let dir = store.library.appendingPathComponent("FTP").appendingPathComponent(UUID().uuidString)
        let username = user,password = pass
        do {
            try await Task.detached {
                let fm = FileManager.default
                try fm.createDirectory(at:dir,withIntermediateDirectories:true)
                let temp = dir.appendingPathComponent(".partial")
                do { try fetchFTP(u,to:temp,user:username,password:password);try fm.moveItem(at:temp,to:dir.appendingPathComponent(u.lastPathComponent)) }
                catch { try? fm.removeItem(at:dir);throw error }
            }.value
            status = "تم حفظ الملف في Files › Download P › FTP"
        } catch { status = error.localizedDescription }
    }
}
struct TorrentRemote:View {
    @AppStorage("rpcURL") private var endpoint = ""
    @State private var source = ""
    @State private var username = ""
    @State private var password = ""
    @State private var sessionID = ""
    @State private var message = ""
    @State private var picker = false
    @State private var metadata:Data?
    @State private var rows = [RowData]()
    @State private var busy = false
    private struct RowData:Identifiable { var id:Int;var name:String;var progress:Double }
    var body:some View {
        Form {
            Section("Transmission RPC") {
                TextField("https://host/transmission/rpc",text:$endpoint).keyboardType(.URL).textInputAutocapitalization(.never)
                TextField("اسم المستخدم",text:$username).textInputAutocapitalization(.never)
                SecureField("كلمة المرور",text:$password)
                Text("تُحفظ الملفات على جهاز Transmission الذي تختاره.")
            }
            TextField("magnet: أو رابط torrent",text:$source).textInputAutocapitalization(.never)
            Button("اختيار ملف torrent") { picker = true }
            if let metadata { Text(sizeString(Int64(metadata.count)));Button("إلغاء اختيار الملف") { self.metadata = nil } }
            Button("إرسال المهمة") { call {
                let args = metadata.map{["metainfo":$0.base64EncodedString()]} ?? ["filename":source]
                guard metadata != nil || source.hasPrefix("magnet:?") || ["https","http"].contains(URL(string:source)?.scheme ?? "") else { throw Failure("أدخل رابط Magnet أو ملف torrent") }
                _ = try await rpc("torrent-add",args); try await refresh();metadata = nil;source = ""
            } }.disabled(busy)
            Button("تحديث القائمة") { call { try await refresh() } }.disabled(busy)
            ForEach(rows) { r in VStack(alignment:.leading) { Text(r.name); ProgressView(value:r.progress);HStack {
                Button("إيقاف مؤقت") { call { _ = try await rpc("torrent-stop",["ids":[r.id]]);try await refresh() } }
                Button("استئناف") { call { _ = try await rpc("torrent-start",["ids":[r.id]]);try await refresh() } }
            }.buttonStyle(.borderless) } }
            Text(message)
        }.navigationTitle("BitTorrent و Magnet").fileImporter(isPresented:$picker,allowedContentTypes:[.data]) { result in
            do { let url = try result.get(), access = url.startAccessingSecurityScopedResource();defer {if access {url.stopAccessingSecurityScopedResource()}}
                guard (try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0) <= 8388608 else { throw Failure("ملف torrent كبير") };metadata = try Data(contentsOf:url)
            } catch { message = error.localizedDescription }
        }
    }
    private func call(_ action:@escaping () async throws ->Void) { busy = true;Task { defer {busy = false}; do {try await action();message = ""} catch {message = error.localizedDescription} } }
    private func refresh() async throws {
        let result = try await rpc("torrent-get",["fields":["id","name","percentDone"]])
        rows = (result["torrents"] as? [[String:Any]] ?? []).compactMap { row in
            guard let id = row["id"] as? Int,let name = row["name"] as? String else {return nil}
            return RowData(id:id,name:name,progress:row["percentDone"] as? Double ?? 0)
        }
    }
    private func rpc(_ method:String,_ args:[String:Any]) async throws->[String:Any] {
        guard let u = URL(string:endpoint),u.host != nil,u.scheme == "https" || (u.scheme == "http" && ["localhost","127.0.0.1"].contains(u.host ?? "")) else {throw Failure("استخدم HTTPS أو خادما محليا")}
        for _ in 0..<2 {
            var request = URLRequest(url:u);request.httpMethod = "POST"
            request.setValue("application/json",forHTTPHeaderField:"Content-Type")
            request.setValue(sessionID,forHTTPHeaderField:"X-Transmission-Session-Id")
            request.httpBody = try JSONSerialization.data(withJSONObject:["method":method,"arguments":args])
            let (bytes,r) = try await URLSession.shared.data(for:request,delegate:DAVLogin(u,username,password))
            if let http = r as? HTTPURLResponse,http.statusCode == 409,let token = http.value(forHTTPHeaderField:"X-Transmission-Session-Id") { sessionID = token;continue }
            guard let obj = try JSONSerialization.jsonObject(with:bytes) as? [String:Any],obj["result"] as? String == "success" else {throw Failure("تعذر تنفيذ طلب Transmission")}
            return obj["arguments"] as? [String:Any] ?? [:]
        }
        throw Failure("تعذر تأكيد جلسة Transmission")
    }
}
