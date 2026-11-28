import SwiftUI
import NaturalLanguage

struct SyncSource:Codable,Identifiable {
    var id = UUID()
    var url:URL
    var hours:Int
    var queue:String
    var lastCheck:Date?
    var validator:String?
    var job:UUID?
    var problem:String?
}
@MainActor final class SyncSources:ObservableObject {
    static let shared = SyncSources()
    @Published var sources:[SyncSource]
    private var checking = Set<UUID>()
    init() { sources = UserDefaults.standard.data(forKey:"syncSources").flatMap{try? JSONDecoder().decode([SyncSource].self,from:$0)} ?? [] }
    func save(){UserDefaults.standard.set(try? JSONEncoder().encode(sources),forKey:"syncSources")}
    func due(){ for source in sources where Date().timeIntervalSince(source.lastCheck ?? .distantPast)>=Double(source.hours)*3600 {check(source)} }
    func check(_ source:SyncSource){
        guard checking.insert(source.id).inserted else {return}
        Task {
            defer{checking.remove(source.id)}
            do {
                var req = URLRequest(url:source.url);req.httpMethod = "HEAD";req.cachePolicy = .reloadIgnoringLocalCacheData
                let (_,res) = try await URLSession.shared.data(for:req)
                guard let http = res as? HTTPURLResponse,(200..<300).contains(http.statusCode) else {throw Failure("تعذر التحقق من إصدار الملف")}
                guard let version = http.value(forHTTPHeaderField:"ETag") ?? http.value(forHTTPHeaderField:"Last-Modified") else {throw Failure("الخادم لا يعلن ETag أو Last-Modified")}
                guard let i = sources.firstIndex(where:{$0.id == source.id}) else {return}
                let state = Transfers.shared.jobs.first(where:{$0.id == sources[i].job})?.state
                if sources[i].validator != version || state == .failed || state == nil {
                    sources[i].job = Transfers.shared.add([source.url],queue:source.queue,lanes:4,date:.now,cellular:true).first
                    sources[i].validator = version
                }
                sources[i].problem = nil;sources[i].lastCheck = .now;save()
            } catch {
                if let i = sources.firstIndex(where:{$0.id == source.id}){sources[i].problem = error.localizedDescription;sources[i].lastCheck = .now;save()}
            }
        }
    }
}
struct SyncScreen:View {
    @ObservedObject var sync = SyncSources.shared
    @State private var raw = ""
    @State private var hours = 24
    var body:some View {
        Form {
            TextField("https://…",text:$raw).textInputAutocapitalization(.never).keyboardType(.URL)
            Stepper("عدد الساعات بين الفحوص · \(hours)",value:$hours,in:1...720)
            Button("إضافة مصدر مزامنة") {
                guard let url = URL(string:raw),url.host != nil,["https","http"].contains(url.scheme ?? "") else {return}
                let source = SyncSource(url:url,hours:hours,queue:"Sync")
                sync.sources.append(source);sync.save();sync.check(source);raw = ""
            }
            ForEach(sync.sources){source in Section(source.url.lastPathComponent){
                Text(source.url.absoluteString).font(.caption)
                if let error = source.problem {Text(error)}
                if let when = source.lastCheck { Text(when,style:.relative) }
                Button("تحقق الآن"){sync.check(source)}
                Button("إزالة المصدر",role:.destructive){sync.sources.removeAll{$0.id == source.id};sync.save()}
            }}
        }.navigationTitle("مزامنة الملفات")
    }
}
enum SemanticCategory {
    // Use the on-device word embedding only for otherwise uncategorized filenames.
    static func guess(_ text:String)->String? {
        let languages:[NLLanguage] = [.english,.arabic]
        let words = text.lowercased().components(separatedBy:CharacterSet.letters.inverted).filter{!$0.isEmpty}
        let categories = ["Documents":["report","lecture","paper","book","بحث","كتاب"],"Video":["film","video","movie","فيديو"],"Audio":["music","album","song","صوت"],"Models":["model","weights","نموذج"]]
        var best:(String,Double)?
        for lang in languages {
            guard let embedding = NLEmbedding.wordEmbedding(for:lang) else {continue}
            for w in words where embedding.contains(w){
                for (category,seeds) in categories {
                    for seed in seeds where embedding.contains(seed) {
                        let d = embedding.distance(between:w,and:seed)
                        if d < 0.55 && d < (best?.1 ?? .infinity) {best = (category,d)}
                    }
                }
            }
        }
        return best?.0
    }
}
