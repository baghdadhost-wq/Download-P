import Foundation
import CryptoKit
import SwiftSoup
import SwiftUI
import WebKit

struct SiteProject: Identifiable,Codable {
    var id = UUID()
    var url:URL
    var depth:Int
    var extensions:String
    var exclusions:String
    var interval:Int
    var last:Date?
    var count = 0
    var root: URL {
        FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("Sites").appendingPathComponent(id.uuidString)
    }
}
private struct Visit { let url:URL; let depth:Int }
private func archive(_ project:SiteProject) async throws -> Int {
    let fm = FileManager.default
    try fm.createDirectory(at:project.root,withIntermediateDirectories:true)
    let ext = Set(project.extensions.lowercased().split(separator:",").map { $0.trimmingCharacters(in:.whitespaces) })
    let excluded = project.exclusions.split(separator:",").map { $0.trimmingCharacters(in:.whitespaces) }.filter { !$0.isEmpty }
    func filename(_ url:URL)->String {
        if url == project.url { return "index.html" }
        let key = SHA256.hash(data:Data(url.absoluteString.utf8)).map { String(format:"%02x",$0) }.joined()
        let suffix = url.pathExtension.isEmpty ? "html" : url.pathExtension
        return key+"."+suffix
    }
    var pending = [Visit(url:project.url,depth:0)]
    var known:Set<URL> = [project.url]
    var cursor = 0
    var saved = 0
    while cursor < pending.count {
        try Task.checkCancellation()
        let v = pending[cursor]; cursor += 1
        let (temp,response) = try await URLSession.shared.download(from:v.url)
        defer { try? fm.removeItem(at:temp) }
        guard let final = response.url, final.host == project.url.host, let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            if cursor == 1 { throw Failure("تعذر فتح الموقع") }
            continue
        }
        let dest = project.root.appendingPathComponent(filename(v.url))
        if response.mimeType == "text/html" {
            let doc = try SwiftSoup.parse(try String(contentsOf:temp,encoding:.utf8),final.absoluteString)
            for e in try doc.select("a[href],img[src],link[href],video[src],audio[src],source[src],script[src]") {
                let attr = e.hasAttr("href") ? "href" : "src"
                let raw = try e.absUrl(attr)
                guard var parts = URLComponents(string:raw), ["http","https"].contains(parts.scheme ?? "") else { continue }
                let fragment = parts.fragment; parts.fragment = nil
                guard let target = parts.url else { continue }
                _ = try e.attr(attr,raw)
                let next = v.depth+(e.tagName() == "a" ? 1 : 0)
                guard next <= project.depth, target.host == project.url.host,
                      !excluded.contains(where:{target.path.contains($0)}),
                      ext.isEmpty || target.pathExtension.isEmpty || ["html","htm"].contains(target.pathExtension.lowercased()) || ext.contains(target.pathExtension.lowercased()) else { continue }
                if !known.contains(target) {
                    guard pending.count < 1000 else { continue }
                    known.insert(target); pending.append(Visit(url:target,depth:next))
                }
                _ = try e.attr(attr,filename(target)+(fragment.map{"#"+$0} ?? ""))
            }
            try doc.select("base").remove()
            try doc.outerHtml().write(to:dest,atomically:true,encoding:.utf8)
        } else {
            if fm.fileExists(atPath:dest.path) { _ = try fm.replaceItemAt(dest,withItemAt:temp) }
            else { try fm.moveItem(at:temp,to:dest) }
        }
        saved += 1
    }
    return saved
}
final class Archives: ObservableObject {
    static let shared = Archives()
    @Published var projects:[SiteProject]
    @Published var active = Set<UUID>()
    @Published var message = ""
    init() { projects = (UserDefaults.standard.data(forKey:"sites").flatMap { try? JSONDecoder().decode([SiteProject].self,from:$0) }) ?? [] }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(projects),forKey:"sites") }
    func refreshDue() { for p in projects where p.interval > 0 && Date().timeIntervalSince(p.last ?? .distantPast) >= Double(p.interval)*86400 { run(p) } }
    func run(_ p:SiteProject) {
        guard active.insert(p.id).inserted else { return }
        Task { @MainActor in
            defer { active.remove(p.id) }
            do {
                let n = try await archive(p)
                if let i = projects.firstIndex(where:{$0.id == p.id}) { projects[i].last = .now; projects[i].count = n; save() }
            } catch { message = error.localizedDescription }
        }
    }
}
private struct ArchivePage:UIViewRepresentable {
    let project:SiteProject
    func makeUIView(context:Context)->WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        let view = WKWebView(frame:.zero,configuration:config)
        view.loadFileURL(project.root.appendingPathComponent("index.html"),allowingReadAccessTo:project.root)
        view.allowsBackForwardNavigationGestures = true
        return view
    }
    func updateUIView(_ view:WKWebView,context:Context) {}
}
struct SitesScreen:View {
    @ObservedObject var archives = Archives.shared
    @State private var raw = ""
    @State private var depth = 1
    @State private var ext = ""
    @State private var exclude = ""
    @State private var days = 0
    var body:some View {
        Form {
            TextField("رابط الموقع",text:$raw).textInputAutocapitalization(.never).keyboardType(.URL)
            Stepper("عمق الصفحات · \(depth)",value:$depth,in:0...8)
            TextField("امتدادات مفصولة بفواصل",text:$ext)
            TextField("مسارات مستثناة مفصولة بفواصل",text:$exclude)
            Stepper("التحديث عند فتح التطبيق كل عدد أيام · \(days)",value:$days,in:0...30)
            Button("حفظ الموقع وتنزيله") {
                guard let url = URL(string:raw),url.host != nil,["https","http"].contains(url.scheme ?? "") else { archives.message = "تحقق من عنوان الموقع"; return }
                let p = SiteProject(url:url,depth:depth,extensions:ext,exclusions:exclude,interval:days)
                archives.projects.append(p); archives.save(); archives.run(p)
            }
            ForEach(archives.projects) { p in
                Section(p.url.host ?? "") {
                    if archives.active.contains(p.id) { ProgressView() }
                    else { Button("تحديث المشروع") { archives.run(p) } }
                    if p.count > 0 { NavigationLink("تصفح النسخة المحفوظة (\(p.count))") { ArchivePage(project:p) } }
                }
            }
            if !archives.message.isEmpty { Text(archives.message) }
        }.navigationTitle("أرشيف المواقع")
    }
}
