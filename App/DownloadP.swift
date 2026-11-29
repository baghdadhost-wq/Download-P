import SwiftUI
import UIKit

final class Lifecycle: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String, completionHandler: @escaping () -> Void) {
        if identifier == Transfers.identifier {
            Transfers.shared.backgroundFinished = completionHandler
            Transfers.shared.finishEvents()
        } else if identifier == OfflineVideo.identifier {
            OfflineVideo.shared.finished = completionHandler
            OfflineVideo.shared.finishEvents()
        } else { completionHandler() }
    }
}
@main struct DownloadP: App {
    @UIApplicationDelegateAdaptor(Lifecycle.self) var lifecycle
    @StateObject private var store = Transfers.shared
    init() {
        #if DEBUG
        if let raw = UserDefaults.standard.string(forKey:"DownloadPTestURL"),
           let url = URL(string:raw),url.host == "127.0.0.1" {
            Transfers.shared.add([url],queue:"Simulator",lanes:4,date:.now,cellular:true)
        }
        #endif
    }
    var body: some Scene {
        WindowGroup {
            Home().environmentObject(store).onOpenURL { incoming in
                guard incoming.scheme == "downloadp", incoming.host == "add",
                      let raw = URLComponents(url:incoming,resolvingAgainstBaseURL:false)?.queryItems?.first(where:{$0.name=="url"})?.value,
                      let url = URL(string:raw) else { return }
                store.add([url],queue:"Main",lanes:4,date:.now,cellular:true)
            }
        }
    }
}
struct Home: View {
    @EnvironmentObject var store: Transfers
    @State private var search = ""
    @Environment(\.scenePhase) private var phase
    @State private var adding = false
    @AppStorage("fileOrder") var order = 0
    @AppStorage("semantic") var semantic = false
    @AppStorage("theme") var theme = 0
    var body: some View {
        TabView {
            NavigationStack {
                List {
                    ForEach(Array(Set(store.jobs.map(\.queue))).sorted(), id:\.self) { queue in
                        let group = store.jobs.filter { $0.queue == queue && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) }
                        let sorted = order == 1 ? group.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } : order == 2 ? group.sorted { $0.total > $1.total } : group
                        if !group.isEmpty {
                            Section {
                                ForEach(sorted) { job in
                                    NavigationLink { Details(id:job.id) } label: { Row(job:job) }
                                }
                            } header: {
                                HStack { Text(queue); Spacer()
                                    Menu {
                                        Button("تشغيل الطابور") { for j in group { store.resume(j.id) } }
                                        Button("إيقاف الطابور") { for j in group { store.pause(j.id) } }
                                        ForEach(1...8,id:\.self) { n in Button("التزامن · \(n)") {
                                            UserDefaults.standard.set(n,forKey:"limit."+queue); store.pump()
                                        } }
                                    } label: { Image(systemName:"ellipsis.circle") }
                                }
                            }
                        }
                    }
                }
                .overlay { if store.jobs.isEmpty { ContentUnavailableView("التنزيلات",systemImage:"arrow.down.circle",description:Text("أضف رابطا لبدء التنزيل")) } }
                .navigationTitle("التنزيلات").searchable(text:$search)
                .dropDestination(for:URL.self) { urls,_ in store.add(urls,queue:"Main",lanes:4,date:.now,cellular:true); return !urls.isEmpty }
                .toolbar { Menu { Picker("الترتيب",selection:$order) { Text("الأولوية").tag(0);Text("الاسم").tag(1);Text("الحجم").tag(2) } } label: { Image(systemName:"arrow.up.arrow.down") }; Button { adding = true } label: { Label("إضافة",systemImage:"plus") }.keyboardShortcut("n") }
            }.tabItem { Label("التنزيلات",systemImage:"arrow.down.circle") }
            MediaScreen().tabItem { Label("الوسائط",systemImage:"play.rectangle") }
            BrowserScreen().tabItem { Label("المتصفح",systemImage:"globe") }
            NavigationStack {
                Form {
                    Picker("المظهر",selection:$theme) { Text("النظام").tag(0); Text("فاتح").tag(1); Text("داكن").tag(2) }
                    Button("تبديل أيقونة التطبيق") {
                        UIApplication.shared.setAlternateIconName(UIApplication.shared.alternateIconName == nil ? "Amber" : nil) { e in if let e { DispatchQueue.main.async { store.notice = e.localizedDescription } } }
                    }
                    Toggle("تصنيف الأسماء بالذكاء المحلي",isOn:$semantic)
                    NavigationLink("مزامنة الملفات") { SyncScreen() }
                    AgentField()
                    NavigationLink("الشبكة والإشعارات والموارد") { NetworkSettings() }
                    NavigationLink("الجداول وحدود البيانات") { PolicyScreen() }
                    NavigationLink("بيانات الدخول") { LoginScreen() }
                    NavigationLink("خوادم WebDAV و SFTP") { RemoteFiles() }
                    NavigationLink("FTP") { FTPForm() }
                    NavigationLink("BitTorrent و Magnet") { TorrentRemote() }
                    NavigationLink("لوحة التحكم و REST API") { ControlPanel() }
                    NavigationLink("تنزيل المواقع وتصفحها دون إنترنت") { SitesScreen() }
                    Link("إصدارات التطبيق وملفات البناء",destination:URL(string:"https://github.com/baghdadhost-wq/Download-P/actions/workflows/ios.yml")!)
                    ShareLink(item:store.diagnosticExport) { Label("تصدير تشخيص النقل",systemImage:"stethoscope") }
                    ShareLink(item:store.jobs.map { $0.url.absoluteString }.joined(separator:"\n")) { Label("تصدير الروابط",systemImage:"square.and.arrow.up") }
                }.navigationTitle("الإعدادات")
            }.tabItem { Label("الإعدادات",systemImage:"gear") }
        }.onAppear { Archives.shared.refreshDue(); SyncSources.shared.due(); store.importShares() }.onChange(of:phase) { _,state in if state == .active { store.importShares(); Archives.shared.refreshDue(); SyncSources.shared.due() } }.preferredColorScheme(theme == 0 ? nil : theme == 1 ? .light : .dark)
        .sheet(isPresented:$adding) { AddSheet() }
        .alert("تنبيه",isPresented:Binding(get:{store.notice != nil},set:{ if !$0 { store.notice = nil } })) { Button("حسنا") { store.notice = nil } } message: { Text(store.notice ?? "") }
    }
}
struct AgentField: View {
    @AppStorage("agent") var agent = ""
    @AppStorage("captureTypes") var extensions = "zip,pdf,gguf,safetensors,mp4,m4a,mp3"
    @AppStorage("excludeLinks") var excludes = ""
    var body: some View {
        Section("إعدادات المتصفح") {
            TextField("User-Agent",text:$agent).textInputAutocapitalization(.never)
            TextField("امتدادات الالتقاط",text:$extensions).textInputAutocapitalization(.never)
            TextField("مواقع أو مسارات مستثناة",text:$excludes).textInputAutocapitalization(.never)
        }
    }
}
func sizeString(_ bytes:Int64) -> String { ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file) }
struct Row: View {
    @EnvironmentObject var store: Transfers
    let job: Transfer
    var body: some View {
        let total = job.total
        let got = store.received(job)
        let speed = job.pieces.reduce(0) { $0 + store.rates[$1.id,default:0] }
        VStack(alignment:.leading,spacing:6) {
            Text(job.name).lineLimit(2)
            if total > 0 { ProgressView(value:min(1,Double(got)/Double(total))) }
            HStack {
                Text(LocalizedStringKey(["queued":"بالانتظار","running":"جار التنزيل","paused":"متوقف مؤقتا","failed":"تعذر التنزيل","done":"مكتمل"][job.state.rawValue] ?? ""))
                Spacer(); Text(sizeString(got) + (total >= 0 ? " / "+sizeString(total) : ""))
            }.font(.caption)
            if job.state == .running && speed > 0 {
                Text(sizeString(Int64(speed))+"/s" + (total > got ? " · \(Int(Double(total-got)/speed)) s" : "")).font(.caption.monospacedDigit())
            }
        }.padding(.vertical,4)
    }
}
struct Details: View {
    @EnvironmentObject var store: Transfers
    let id: UUID
    @State private var exportFile = false
    @State private var newName = ""
    @State private var category = ""
    @State private var replacement = ""
    @State private var queue = ""
    var body: some View {
        Form {
            if let j = store.jobs.first(where:{$0.id == id}) {
                Row(job:j)
                if j.url.pathExtension.lowercased() == "zip" { NavigationLink("معاينة محتويات ZIP") { ZipPreview(url:j.url) } }
                if let e = j.error { Text(e).foregroundStyle(.red) }
                if [.queued,.running].contains(j.state) { Button("إيقاف مؤقت") { store.pause(id) } }
                if [.paused,.failed].contains(j.state) {
                    TextField("رابط بديل (اختياري)",text:$replacement).keyboardType(.URL).textInputAutocapitalization(.never)
                    Button("استئناف") { if replacement.isEmpty { store.resume(id) } else if let u = URL(string:replacement), ["http","https"].contains(u.scheme ?? ""), u.host != nil { store.resume(id,replacement:u) } else { store.notice = "تحقق من الرابط البديل" } }
                }
                if j.state == .done {
                    Button("حفظ نسخة في مجلد أختاره") {exportFile = true}.sheet(isPresented:$exportFile){ExportFile(url:store.file(j))}
                    ShareLink(item:store.file(j)) { Label("فتح أو مشاركة الملف",systemImage:"square.and.arrow.up") }
                    TextField("اسم الملف",text:$newName)
                    TextField("التصنيف",text:$category)
                    Button("حفظ الاسم والتصنيف") { store.organize(id,name:newName.isEmpty ? j.name : newName,category:category.isEmpty ? j.category : category) }
                    Text(j.digest ?? "").font(.caption.monospaced()).textSelection(.enabled)
                }
                LabeledContent("التصنيف",value:j.category)
                LabeledContent("متوسط السرعة منذ الإضافة",value:sizeString(Int64(Double(store.received(j))/max(1,Date().timeIntervalSince(j.created))))+"/s")
                TextField("اسم الطابور",text:$queue)
                Button("نقل إلى الطابور") { store.move(id,queue:queue) }.disabled(queue.isEmpty)
                Button("رفع الأولوية") { store.prioritize(id) }
                Section("الاتصالات النشطة") {
                    ForEach(j.pieces.filter { !$0.complete }) { p in
                        LabeledContent(p.end >= 0 ? "\(p.start)…\(p.end)" : "HTTP",value:sizeString(Int64(store.rates[p.id,default:0]))+"/s").font(.caption)
                    }
                }
            }
        }.navigationTitle("تفاصيل الملف")
    }
}
struct AddSheet: View {
    @EnvironmentObject var store: Transfers
    @Environment(\.dismiss) var dismiss
    @State private var input = ""
    @State private var queue = "Main"
    @State private var lanes = 4
    @State private var adaptiveRanges = false
    @State private var later = false
    @State private var when = Date()
    @State private var cellular = true
    @State private var hash = ""
    @State private var repo = ""
    @State private var busy = false
    @State private var error = ""
    @State private var last = 100
    var body: some View {
        NavigationStack {
            Form {
                Section("روابط الملفات") {
                    TextEditor(text:$input).frame(minHeight:85).textInputAutocapitalization(.never).autocorrectionDisabled()
                    PasteButton(payloadType:String.self) { input += "\n" + $0.joined(separator:"\n") }
                    if input.contains("{000}") {
                        Stepper("عدد الروابط · \(last)",value:$last,in:1...1000)
                    } else { Text("للتسلسل الرقمي ضع {000} مكان الرقم.").font(.caption) }
                }
                Section("Hugging Face") {
                    TextField("owner/model",text:$repo).textInputAutocapitalization(.never)
                    Button("استيراد ملفات النموذج") { Task { await model() } }.disabled(busy || repo.isEmpty)
                }
                Section {
                    TextField("اسم الطابور",text:$queue)
                    Stepper("الاتصالات لكل ملف · \(lanes)",value:$lanes,in:1...32)
                    Toggle("إعادة توزيع النطاقات أثناء التنزيل",isOn:$adaptiveRanges)
                    Toggle("السماح بالبيانات الخلوية",isOn:$cellular)
                    Toggle("تحديد وقت البدء",isOn:$later)
                    if later { DatePicker("البداية",selection:$when,in:Date()...) }
                    TextField("SHA-256 (اختياري لملف واحد)",text:$hash).textInputAutocapitalization(.never)
                }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }.navigationTitle("تنزيل جديد").toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) { Button("إضافة") {
                    let rows = input.split(whereSeparator:{$0.isWhitespace}).map(String.init).flatMap { line in
                        line.contains("{000}") ? (1...last).map { line.replacingOccurrences(of:"{000}",with:String(format:"%03d",$0)) } : [line]
                    }
                    let urls = rows.compactMap(URL.init(string:)).filter { ["http","https"].contains($0.scheme ?? "") && $0.host != nil }
                    guard !urls.isEmpty, urls.count == rows.count else { error = "تحقق من روابط HTTP أو HTTPS"; return }
                    guard hash.isEmpty || (urls.count == 1 && hash.count == 64 && hash.allSatisfy(\.isHexDigit)) else { error = "تحقق من قيمة SHA-256"; return }
                    store.add(urls,queue:queue.isEmpty ? "Main" : queue,lanes:lanes,date:later ? when : .now,cellular:cellular,hash:hash.isEmpty ? nil : hash,adaptiveRanges:adaptiveRanges)
                    dismiss()
                } }
            }
        }
    }
    func model() async {
        struct Model: Decodable { struct Sibling: Decodable { var rfilename:String }; var sha:String; var siblings:[Sibling] }
        busy = true; defer { busy = false }
        do {
            let path = repo.split(separator:"/")
            guard path.count == 2, !repo.contains(".."), repo.range(of:"^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$",options:.regularExpression) != nil else { throw Failure("اكتب اسم المالك والنموذج") }
            let base = URL(string:"https://huggingface.co")!
            let (data,response) = try await URLSession.shared.data(from:base.appendingPathComponent("api/models/"+repo))
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure("تعذر العثور على نموذج عام") }
            let m = try JSONDecoder().decode(Model.self,from:data)
            input += "\n" + m.siblings.map { base.appendingPathComponent(repo+"/resolve/"+m.sha+"/"+$0.rfilename).absoluteString }.joined(separator:"\n")
        } catch { self.error = error.localizedDescription }
    }
}
