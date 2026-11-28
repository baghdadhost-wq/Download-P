import AppIntents
import Network
import SwiftUI
import Security
import UniformTypeIdentifiers

struct AddDownload: AppIntent {
    static var title: LocalizedStringResource = "إضافة تنزيل"
    static var description = IntentDescription("إضافة رابط ملف إلى طابور التنزيل في الخلفية.")
    @Parameter(title:"رابط الملف") var url: URL
    @Parameter(title:"الطابور",default:"Main") var queue:String
    @MainActor func perform() async throws -> some IntentResult {
        guard ["http","https"].contains(url.scheme?.lowercased() ?? ""),url.host != nil else { throw Failure("رابط غير صالح") }
        Transfers.shared.add([url],queue:queue,lanes:4,date:.now,cellular:true)
        return .result()
    }
}
enum Vault {
    static func data(_ key:String)->Data? {
        var query = base(key)
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary,&result) == errSecSuccess else { return nil }
        return result as? Data
    }
    static func base(_ key:String)->[String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"DownloadP",kSecAttrAccount as String:key]
    }
    static func put(_ value:Data,key:String)throws {
        var q = base(key)
        let attrs:[String:Any] = [kSecValueData as String:value,kSecAttrAccessible as String:kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        var code = SecItemUpdate(q as CFDictionary,attrs as CFDictionary)
        if code == errSecItemNotFound {
            q.merge(attrs){_,new in new}; code = SecItemAdd(q as CFDictionary,nil)
        }
        guard code == errSecSuccess else { throw Failure("Keychain · \(code)") }
    }
}
struct Login:Codable { var user:String; var password:String }
struct LoginScreen:View {
    @State private var host = ""
    @State private var username = ""
    @State private var password = ""
    @State private var message = ""
    var body:some View {
        Form {
            TextField("عنوان الموقع مع https://",text:$host).keyboardType(.URL).textInputAutocapitalization(.never)
            TextField("اسم المستخدم",text:$username).textInputAutocapitalization(.never)
            SecureField("كلمة المرور",text:$password)
            Button("حفظ في سلسلة المفاتيح") {
                guard let url = URL(string:host),url.scheme == "https",let name = url.host,!username.isEmpty else { message = "أدخل عنوان HTTPS واسم المستخدم"; return }
                do {
                    try Vault.put(JSONEncoder().encode(Login(user:username,password:password)),key:"login."+name.lowercased()+".\(url.port ?? 443)")
                    password = ""; message = "تم الحفظ"
                } catch { message = error.localizedDescription }
            }
            if !message.isEmpty { Text(message) }
        }.navigationTitle("بيانات دخول الموقع")
    }
}
final class ControlServer:ObservableObject {
    static let shared = ControlServer()
    @Published var running = false
    @Published var message = ""
    @Published var token = ""
    private var listener:NWListener?
    private var clients = [UUID:NWConnection]()
    @Published var lan = false
    private let port:UInt16 = 17851
    static func identity(_ data:Data,_ pass:String)throws ->SecIdentity {
        var items:CFArray?
        let result = SecPKCS12Import(data as CFData,[kSecImportExportPassphrase as String:pass] as CFDictionary,&items)
        guard result == errSecSuccess,let value = (items as? [[String:Any]])?.first?[kSecImportItemIdentity as String] else { throw Failure("تعذر قراءة هوية TLS ومفتاحها الخاص") }
        return value as! SecIdentity
    }
    var address:String { lan ? "https://"+(UserDefaults.standard.string(forKey:"controlHost") ?? "localhost")+":\(port)" : "http://127.0.0.1:\(port)" }
    func start() {
        guard listener == nil else { return }
        do {
            if let data = Vault.data("control"),let secret = String(data:data,encoding:.utf8) { token = secret }
            else { token = UUID().uuidString+UUID().uuidString; try Vault.put(Data(token.utf8),key:"control") }
            let l:NWListener
            if lan {
                guard let host = UserDefaults.standard.string(forKey:"controlHost"),!host.isEmpty,URL(string:address)?.host == host else { throw Failure("تحقق من اسم المضيف") }
                guard let data = Vault.data("controlIdentity"),let password = Vault.data("controlPass"),
                      let identity = sec_identity_create(try Self.identity(data,String(decoding:password,as:UTF8.self))) else { throw Failure("استورد شهادة الخادم أولا") }
                let tls = NWProtocolTLS.Options()
                sec_protocol_options_set_local_identity(tls.securityProtocolOptions,identity)
                sec_protocol_options_set_min_tls_protocol_version(tls.securityProtocolOptions,.TLSv12)
                l = try NWListener(using:NWParameters(tls:tls,tcp:NWProtocolTCP.Options()),on:NWEndpoint.Port(rawValue:port)!)
            } else {
                let p = NWParameters.tcp
                p.requiredLocalEndpoint = .hostPort(host:"127.0.0.1",port:NWEndpoint.Port(rawValue:port)!)
                l = try NWListener(using:p)
            }
            listener = l
            l.stateUpdateHandler = { [weak self,weak l] state in
                guard let self, self.listener === l else { return }
                switch state {
                case .ready: self.running = true
                case .failed(let err): self.message = err.localizedDescription; self.stop()
                default: break
                }
            }
            l.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
            l.start(queue:.main)
        } catch { message = error.localizedDescription }
    }
    func stop() {
        listener?.cancel(); listener = nil; running = false
        for c in clients.values { c.cancel() }; clients.removeAll()
    }
    private func accept(_ c:NWConnection) {
        guard clients.count < 12 else { c.cancel(); return }
        let id = UUID()
        clients[id] = c
        c.start(queue:.main)
        DispatchQueue.main.asyncAfter(deadline:.now()+8) { [weak self] in self?.clients.removeValue(forKey:id)?.cancel() }
        read(id,c,Data())
    }
    private func read(_ id:UUID,_ c:NWConnection,_ previous:Data) {
        c.receive(minimumIncompleteLength:1,maximumLength:16384) { [weak self] chunk,_,ended,error in
            guard let self,clients[id] != nil else { return }
            var data = previous; data.append(chunk ?? Data())
            guard data.count <= 65536, error == nil else { clients.removeValue(forKey:id)?.cancel(); return }
            if let split = data.range(of:Data("\r\n\r\n".utf8)),
               let header = String(data:data[..<split.lowerBound],encoding:.utf8) {
                let lines = header.components(separatedBy:"\r\n")
                let request = (lines.first ?? "").split(separator:" ")
                var headers = [String:String]()
                for line in lines.dropFirst() {
                    if let colon = line.firstIndex(of:":") { headers[String(line[..<colon]).lowercased()] = String(line[line.index(after:colon)...]).trimmingCharacters(in:.whitespaces) }
                }
                guard request.count == 3,headers["host"]?.lowercased() == (URL(string:address)?.host ?? "").lowercased()+":\(port)",headers["transfer-encoding"] == nil,
                      let length = Int(headers["content-length"] ?? "0"), (0...49152).contains(length) else { respond(id,c,400,"{}"); return }
                if data.count-split.upperBound >= length {
                    let method = String(request[0]), path = String(request[1])
                    if method == "GET",path == "/" { respond(id,c,200,Self.page,html:true); return }
                    guard headers["authorization"] == "Bearer "+token else { respond(id,c,401,"{}"); return }
                    route(id,c,method,path,Data(data[split.upperBound...].prefix(length))); return
                }
            }
            if ended { clients.removeValue(forKey:id)?.cancel() } else { read(id,c,data) }
        }
    }
    private func route(_ id:UUID,_ c:NWConnection,_ method:String,_ path:String,_ body:Data) {
        let store = Transfers.shared
        if method == "GET",path == "/jobs" {
            let rows:[[String:Any]] = store.jobs.map { ["id":$0.id.uuidString,"name":$0.name,"state":$0.state.rawValue,"bytes":store.received($0),"total":$0.total] }
            let json = (try? JSONSerialization.data(withJSONObject:rows)) ?? Data("[]".utf8)
            respond(id,c,200,String(decoding:json,as:UTF8.self)); return
        }
        if method == "POST",path == "/jobs",
           let obj = (try? JSONSerialization.jsonObject(with:body)) as? [String:String],
           let raw = obj["url"],let u = URL(string:raw),["http","https"].contains(u.scheme ?? ""),u.host != nil {
            store.add([u],queue:obj["queue"] ?? "Main",lanes:4,date:.now,cellular:true)
            respond(id,c,201,"{}"); return
        }
        let parts = path.split(separator:"/")
        if method == "POST",parts.count == 3,parts[0] == "jobs",let key = UUID(uuidString:String(parts[1])),store.jobs.contains(where:{$0.id == key}) {
            if parts[2] == "pause" { store.pause(key); respond(id,c,200,"{}"); return }
            if parts[2] == "resume" { store.resume(key); respond(id,c,200,"{}"); return }
        }
        respond(id,c,404,"{}")
    }
    private func respond(_ id:UUID,_ c:NWConnection,_ status:Int,_ text:String,html:Bool = false) {
        let type = html ? "text/html; charset=utf-8" : "application/json"
        let data = Data("HTTP/1.1 \(status) Result\r\nContent-Type: \(type)\r\nContent-Length: \(text.utf8.count)\r\nCache-Control: no-store\r\nX-Frame-Options: DENY\r\nConnection: close\r\n\r\n\(text)".utf8)
        c.send(content:data,completion:.contentProcessed { [weak self] _ in self?.clients.removeValue(forKey:id)?.cancel() })
    }
    static let page = """
    <!doctype html><html lang="ar" dir="rtl"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    <title>Download P</title><style>body{font:17px system-ui;max-width:45rem;margin:2rem auto;padding:1rem}input,button{font:inherit;margin:.3rem;padding:.4rem}li{padding:.5rem}</style>
    <h1>إدارة التنزيلات</h1><input id="key" type="password" placeholder="رمز التحكم"><button id="refresh">تحديث</button>
    <p><input id="url" placeholder="https://"><button id="add">إضافة رابط</button></p><p id="msg"></p><ul id="list"></ul>
    <script>
    async function api(path,method='GET',body){const r=await fetch(path,{method,headers:{Authorization:'Bearer '+key.value,'Content-Type':'application/json'},body:body&&JSON.stringify(body)});if(!r.ok)throw Error(r.status);return r.json()}
    async function show(){list.replaceChildren();for(const j of await api('/jobs')){const li=document.createElement('li');li.textContent=j.name+' · '+j.state+' · '+j.bytes+' B ';for(const [op,title] of [['pause','إيقاف'],['resume','استئناف']]){const b=document.createElement('button');b.textContent=title;b.onclick=()=>run(async()=>{await api('/jobs/'+j.id+'/'+op,'POST');await show()});li.append(b)}list.append(li)}}
    async function run(f){try{msg.textContent='';await f()}catch(e){msg.textContent=String(e)}}
    refresh.onclick=()=>run(show);add.onclick=()=>run(async()=>{await api('/jobs','POST',{url:url.value});await show()});
    </script></html>
    """
}
struct ControlPanel:View {
    @ObservedObject var server = ControlServer.shared
    @State private var identityPicker = false
    @State private var identityPassword = ""
    @AppStorage("controlHost") private var hostname = ""
    var body:some View {
        Form {
            Toggle("إتاحة التحكم عبر الشبكة المحلية باستخدام TLS",isOn:$server.lan).disabled(server.running)
            if server.lan {
                TextField("عنوان IP أو اسم المضيف في الشهادة",text:$hostname).textInputAutocapitalization(.never).disabled(server.running)
                SecureField("كلمة مرور PKCS#12",text:$identityPassword)
                Button("استيراد شهادة الخادم (.p12)") { identityPicker = true }.disabled(server.running)
                Text("يجب أن يثق جهاز التحكم بشهادة الخادم وأن يطابق اسمه عنوان الاتصال.")
            }
            Toggle("تشغيل واجهة التحكم على هذا الجهاز",isOn:Binding(get:{server.running},set:{if $0 {server.start()} else {server.stop()}}))
            if server.running {
                Link("فتح لوحة التحكم",destination:URL(string:server.address)!)
                Text(server.address).textSelection(.enabled)
                Button("نسخ رمز التحكم") { UIPasteboard.general.string = server.token }
                Text("يتطلب الخادم بقاء التطبيق نشطا. يمكن استخدام اللوحة بجانب التطبيق في تعدد النوافذ على الآيباد.")
            }
            if !server.message.isEmpty { Text(server.message) }
        }.navigationTitle("REST API").fileImporter(isPresented:$identityPicker,allowedContentTypes:[.data]) { result in
            do {
                let url = try result.get()
                let scope = url.startAccessingSecurityScopedResource(); defer {if scope { url.stopAccessingSecurityScopedResource() }}
                let data = try Data(contentsOf:url); _ = try ControlServer.identity(data,identityPassword)
                try Vault.put(data,key:"controlIdentity");try Vault.put(Data(identityPassword.utf8),key:"controlPass")
                identityPassword = "";server.message = "تم حفظ الشهادة"
            } catch { server.message = error.localizedDescription }
        }
    }
}
