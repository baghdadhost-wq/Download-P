import SwiftUI
import SwiftSFTP

private final class DAVList:NSObject,XMLParserDelegate {
    var entries = [(String,Bool)]()
    private var href = ""
    private var reading = false
    private var folder = false
    func parser(_ parser:XMLParser,didStartElement name:String,namespaceURI:String?,qualifiedName:String?,attributes:[String:String] = [:]) {
        switch name.lowercased() {
        case "response": href = ""; folder = false
        case "href": reading = true
        case "collection": folder = true
        default: break
        }
    }
    func parser(_ parser:XMLParser,foundCharacters string:String) { if reading { href += string } }
    func parser(_ parser:XMLParser,didEndElement name:String,namespaceURI:String?,qualifiedName:String?) {
        if name.lowercased() == "href" { reading = false }
        if name.lowercased() == "response" { entries.append((href.trimmingCharacters(in:.whitespacesAndNewlines),folder)) }
    }
}
private final class DAVLogin:NSObject,URLSessionTaskDelegate {
    let origin:URL
    let user:String
    let password:String
    init(_ origin:URL,_ user:String,_ password:String) { self.origin = origin; self.user = user; self.password = password }
    func urlSession(_ session:URLSession,task:URLSessionTask,didReceive challenge:URLAuthenticationChallenge,completionHandler:@escaping (URLSession.AuthChallengeDisposition,URLCredential?)->Void) {
        let p = challenge.protectionSpace
        if p.host.lowercased() == origin.host?.lowercased(), p.protocol == "https", p.port == origin.port ?? 443,
           !p.isProxy(), !user.isEmpty, challenge.previousFailureCount == 0,
           [NSURLAuthenticationMethodHTTPBasic,NSURLAuthenticationMethodHTTPDigest,NSURLAuthenticationMethodNTLM,NSURLAuthenticationMethodNegotiate].contains(p.authenticationMethod) {
            completionHandler(.useCredential,URLCredential(user:user,password:password,persistence:.forSession))
        } else { completionHandler(.performDefaultHandling,nil) }
    }
}
struct RemoteFiles: View {
    @EnvironmentObject var store:Transfers
    @State private var mode = 0
    @State private var raw = ""
    @State private var user = ""
    @State private var password = ""
    @State private var key = ""
    @State private var entries = [URL]()
    @State private var directories = Set<URL>()
    @State private var busy = false
    @State private var message = ""
    var body:some View {
        Form {
            Picker("الخادم",selection:$mode) { Text("WebDAV").tag(0); Text("SFTP").tag(1) }
                .onChange(of:mode) { _,_ in entries = []; message = ""; raw = "" }
            TextField(mode == 0 ? "https://host/folder/" : "sftp://host/path/file",text:$raw).keyboardType(.URL).textInputAutocapitalization(.never)
            TextField("اسم المستخدم",text:$user).textInputAutocapitalization(.never)
            SecureField("كلمة المرور",text:$password)
            if mode == 1 { TextField("مفتاح المضيف الموثوق (algorithm base64)",text:$key).textInputAutocapitalization(.never).autocorrectionDisabled() }
            Button(mode == 0 ? "عرض المجلد" : "تنزيل ملف SFTP") { Task { await load() } }.disabled(busy)
            if busy { ProgressView() }
            if !message.isEmpty { Text(message).textSelection(.enabled) }
            ForEach(entries,id:\.self) { u in
                Button { if directories.contains(u) { raw = u.absoluteString; Task { await load() } }
                    else { store.add([u],queue:"WebDAV",lanes:4,date:.now,cellular:true); message = "تمت الإضافة" }
                } label:{ Label(u.lastPathComponent,systemImage:directories.contains(u) ? "folder" : "arrow.down.circle") }
            }
        }.navigationTitle("خوادم الملفات")
    }
    func load() async {
        busy = true; defer { busy = false }
        do {
            guard let u = URL(string:raw), let host = u.host else { throw Failure("تحقق من العنوان") }
            if mode == 0 {
                guard u.scheme == "https" else { throw Failure("استخدم عنوان HTTPS") }
                var req = URLRequest(url:u); req.httpMethod = "PROPFIND"
                req.setValue("1",forHTTPHeaderField:"Depth")
                req.setValue("application/xml",forHTTPHeaderField:"Content-Type")
                req.httpBody = Data("<propfind xmlns='DAV:'><prop><resourcetype/></prop></propfind>".utf8)
                let (data,r) = try await URLSession.shared.data(for:req,delegate:DAVLogin(u,user,password))
                guard (r as? HTTPURLResponse)?.statusCode == 207 else { throw Failure("WebDAV · \((r as? HTTPURLResponse)?.statusCode ?? 0)") }
                let list = DAVList(), xml = XMLParser(data:data)
                xml.shouldProcessNamespaces = true; xml.delegate = list
                guard xml.parse() else { throw Failure("استجابة WebDAV غير صالحة") }
                if !user.isEmpty { try Vault.put(JSONEncoder().encode(Login(user:user,password:password)),key:"login."+host.lowercased()+".\(u.port ?? 443)") }
                directories = []; entries = []
                for (href,folder) in list.entries {
                    guard let item = URL(string:href,relativeTo:u)?.absoluteURL,item.host == u.host,item.scheme == u.scheme,item.port == u.port,item.standardized.path != u.standardized.path,!entries.contains(item) else { continue }
                    entries.append(item); if folder { directories.insert(item) }
                }
                message = "\(entries.count) عناصر"
            } else {
                guard u.scheme == "sftp", !user.isEmpty, !key.isEmpty, !["",".","..","/"].contains(u.lastPathComponent) else { throw Failure("أدخل رابط ملف وبيانات الدخول ومفتاح المضيف") }
                let client = try await SFTPClient.initAndLogin(openSocketIn:TCPLocation(hostname:host,port:u.port ?? 22),hostKeyAcceptance:.shortHandAcceptedKeys([key]),authentication:.init(name:user,auth:.password(password)))
                let dir = store.library.appendingPathComponent("SFTP").appendingPathComponent(UUID().uuidString)
                do {
                    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                    let temp = dir.appendingPathComponent(".partial")
                    try await client.download(from:u.path,to:temp) { _,_,_,_ in true }
                    try FileManager.default.moveItem(at:temp,to:dir.appendingPathComponent(u.lastPathComponent))
                } catch { try? await client.close(); try? FileManager.default.removeItem(at:dir); throw error }
                try await client.close(); message = "تم الحفظ في Files › Download P › SFTP"
            }
        } catch { message = error.localizedDescription }
    }
}
