import AVFoundation
import SwiftUI

private final class Element {
    let name:String
    let a:[String:String]
    var children = [Element]()
    var text = ""
    init(_ name:String,_ attrs:[String:String]) { self.name = name; self.a = attrs }
    func child(_ name:String)->Element? { children.first{$0.name == name} }
}
private final class ManifestParser:NSObject,XMLParserDelegate {
    let root = Element("",[:])
    var stack = [Element]()
    func parser(_ parser:XMLParser,didStartElement name:String,namespaceURI:String?,qualifiedName:String?,attributes:[String:String] = [:]) {
        let n = Element(name,attributes); (stack.last ?? root).children.append(n); stack.append(n)
    }
    func parser(_ parser:XMLParser,foundCharacters string:String) { stack.last?.text += string }
    func parser(_ parser:XMLParser,didEndElement name:String,namespaceURI:String?,qualifiedName:String?) { _ = stack.popLast() }
}
private struct Track:Identifiable {
    let id = UUID()
    var kind:String
    var title:String
    var urls:[URL]
}
private func tracks(_ data:Data,_ origin:URL)throws->[Track] {
    let reader = ManifestParser(), parser = XMLParser(data:data)
    parser.shouldProcessNamespaces = true; parser.delegate = reader
    guard parser.parse(),let mpd = reader.root.child("MPD"),mpd.a["type"] != "dynamic",
          mpd.children.filter({$0.name == "Period"}).count == 1,let period = mpd.child("Period") else { throw Failure("يتطلب DASH ثابتا وفترة واحدة") }
    func seconds(_ raw:String?)->Double? {
        guard let raw,raw.hasPrefix("PT") else { return nil }
        var total = 0.0, digits = ""
        for c in raw.dropFirst(2) {
            if c.isNumber || c == "." { digits.append(c); continue }
            guard let value = Double(digits),["H","M","S"].contains(c) else { return nil }
            total += value*(c == "H" ? 3600 : c == "M" ? 60 : 1); digits = ""
        }
        return total
    }
    let duration = seconds(period.a["duration"] ?? mpd.a["mediaPresentationDuration"])
    var result = [Track]()
    for adaptation in period.children where adaptation.name == "AdaptationSet" {
        for rep in adaptation.children where rep.name == "Representation" {
            let chain = [mpd,period,adaptation,rep]
            guard !chain.contains(where:{$0.child("ContentProtection") != nil}) else { continue }
            var base = origin
            for node in chain {
                if let raw = node.child("BaseURL")?.text.trimmingCharacters(in:.whitespacesAndNewlines),let url = URL(string:raw,relativeTo:base)?.absoluteURL { base = url }
            }
            let mime = rep.a["mimeType"] ?? adaptation.a["mimeType"] ?? ""
            guard mime == "video/mp4" || mime == "audio/mp4" else { continue }
            let kind = mime == "video/mp4" ? "video" : "audio"
            let identifier = rep.a["id"] ?? ""
            let bandwidth = rep.a["bandwidth"] ?? ""
            var urls = [URL]()
            func append(_ pattern:String,_ number:Int64,_ time:Int64)throws {
                var path = pattern.replacingOccurrences(of:"$RepresentationID$",with:identifier).replacingOccurrences(of:"$Bandwidth$",with:bandwidth).replacingOccurrences(of:"$Time$",with:String(time)).replacingOccurrences(of:"$Number$",with:String(number))
                if let match = path.range(of:#"\$Number%0[1-9]d\$"#,options:.regularExpression),let width = Int(String(path[match]).filter(\.isNumber)) {
                    path.replaceSubrange(match,with:String(format:"%0*lld",Int32(width),number))
                }
                guard urls.count < 10000,!path.contains("$"),let url = URL(string:path,relativeTo:base)?.absoluteURL,["https","http"].contains(url.scheme ?? "") else { throw Failure("قالب DASH غير مدعوم") }
                urls.append(url)
            }
            if let list = chain.compactMap({$0.child("SegmentList")}).last {
                guard let initial = list.child("Initialization"),initial.a["range"] == nil,let initPath = initial.a["sourceURL"] else { continue }
                try append(initPath,0,0)
                for segment in list.children where segment.name == "SegmentURL" {
                    guard segment.a["mediaRange"] == nil,let path = segment.a["media"] else { throw Failure("نطاقات DASH المضمنة غير مدعومة") }
                    try append(path,0,0)
                }
            } else if !chain.compactMap({$0.child("SegmentTemplate")}).isEmpty {
                let templates = chain.compactMap{$0.child("SegmentTemplate")}
                let attrs = templates.reduce(into:[String:String]()){ $0.merge($1.a){_,new in new} }
                guard let initial = attrs["initialization"],let media = attrs["media"] else { continue }
                try append(initial,0,0)
                var num = Int64(attrs["startNumber"] ?? "1") ?? 1
                var t:Int64 = 0
                let scale = Int64(attrs["timescale"] ?? "1") ?? 1
                guard scale > 0,num >= 0,num < Int64.max-10000 else { throw Failure("توقيت DASH غير صالح") }
                if let timeline = templates.compactMap({$0.child("SegmentTimeline")}).last {
                    for s in timeline.children where s.name == "S" {
                        if let start = s.a["t"].flatMap(Int64.init) { t = start }
                        let repeats = Int(s.a["r"] ?? "0") ?? -1
                        guard let d = s.a["d"].flatMap(Int64.init),d > 0,(0..<10000).contains(repeats) else { throw Failure("جدول DASH مفتوح أو غير مدعوم") }
                        for _ in 0...repeats {
                            try append(media,num,t); num += 1
                            let sum = t.addingReportingOverflow(d)
                            guard !sum.overflow else { throw Failure("توقيت DASH غير صالح") }; t = sum.partialValue
                        }
                    }
                } else {
                    guard let d = attrs["duration"].flatMap(Int64.init),d > 0,let duration else { continue }
                    let count = ceil(duration*Double(scale)/Double(d))
                    guard (1...9999).contains(count),d <= Int64.max/Int64(count) else { throw Failure("عدد أجزاء DASH غير مدعوم") }
                    for _ in 0..<Int(count) { try append(media,num,t);num += 1;t += d }
                }
            } else if rep.child("BaseURL") != nil { urls = [base] }
            if !urls.isEmpty {
                let label = rep.a["height"].map{$0+"p"} ?? identifier
                result.append(Track(kind:kind,title:label+" · "+bandwidth+" bps",urls:urls))
            }
        }
    }
    guard !result.isEmpty else { throw Failure("تعذر العثور على مسار MP4 غير محمي") }
    return result
}
private func joinTrack(_ files:[URL],_ dest:URL)throws {
    guard FileManager.default.createFile(atPath:dest.path,contents:nil) else { throw Failure("تعذر إنشاء المسار") }
    let out = try FileHandle(forWritingTo:dest); defer { try? out.close() }
    for file in files {
        let f = try FileHandle(forReadingFrom:file); defer {try? f.close()}
        while let data = try f.read(upToCount:1048576),!data.isEmpty { try out.write(contentsOf:data) }
    }
}
struct DashScreen:View {
    @EnvironmentObject var store:Transfers
    @State private var raw = ""
    @State private var options = [Track]()
    @State private var video:UUID?
    @State private var audio:UUID?
    @State private var busy = false
    @State private var message = ""
    @AppStorage("dashJobs") private var jobsData = Data()
    private struct Group:Codable,Identifiable { var id = UUID(); var video:[UUID]; var audio:[UUID] }
    init(initialURL:URL? = nil) { _raw = State(initialValue:initialURL?.absoluteString ?? "") }
    private var groups:[Group] { (try? JSONDecoder().decode([Group].self,from:jobsData)) ?? [] }
    var body:some View {
        Form {
            TextField("https://…/manifest.mpd",text:$raw).keyboardType(.URL).textInputAutocapitalization(.never)
            Button("قراءة الجودات") { Task {
                do {
                    guard let url = URL(string:raw),["http","https"].contains(url.scheme ?? "") else { throw Failure("تحقق من الرابط") }
                    let (bytes,r) = try await URLSession.shared.bytes(from:url)
                    guard (r as? HTTPURLResponse)?.statusCode == 200 else { throw Failure("تعذر قراءة MPD") }
                    var data = Data(); for try await byte in bytes { guard data.count < 4194304 else { throw Failure("ملف MPD كبير") };data.append(byte) }
                    options = try tracks(data,r.url ?? url);video = options.first{$0.kind == "video"}?.id;audio = options.first{$0.kind == "audio"}?.id;message = ""
                } catch { options = []; message = error.localizedDescription }
            } }
            if !options.isEmpty {
                Picker("الفيديو",selection:$video) { Text("بدون").tag(UUID?.none);ForEach(options.filter{$0.kind=="video"}){ Text($0.title).tag(Optional($0.id)) } }
                Picker("الصوت",selection:$audio) { Text("بدون").tag(UUID?.none);ForEach(options.filter{$0.kind=="audio"}){ Text($0.title).tag(Optional($0.id)) } }
                Button("تنزيل المسارات") {
                    let groupID = UUID()
                    func enqueue(_ track:UUID?)->[UUID] {
                        guard let t = options.first(where:{$0.id == track}) else { return [] }
                        return store.add(t.urls,queue:"DASH-"+String(groupID.uuidString.prefix(8)),lanes:1,date:.now,cellular:true)
                    }
                    let group = Group(id:groupID,video:enqueue(video),audio:enqueue(audio))
                    jobsData = (try? JSONEncoder().encode(groups+[group])) ?? jobsData
                }.disabled(video == nil && audio == nil)
            }
            ForEach(groups) { g in
                let ids = Set(g.video+g.audio)
                let complete = store.jobs.filter { ids.contains($0.id) && $0.state == .done }.count
                let dest = store.library.appendingPathComponent(g.id.uuidString+".mp4")
                VStack(alignment:.leading) {
                    Text("DASH · \(complete)/\(ids.count)")
                    if FileManager.default.fileExists(atPath:dest.path) { ShareLink(item:dest) }
                    else { Button("تجميع وتصدير MP4") { Task { await export(g,dest) } }.disabled(complete != ids.count || busy) }
                }
            }
            if busy { ProgressView() }
            if !message.isEmpty { Text(message) }
        }.navigationTitle("DASH")
    }
    private func export(_ g:Group,_ dest:URL) async {
        busy = true;defer { busy = false }
        let map = Dictionary(uniqueKeysWithValues:store.jobs.map { ($0.id,store.file($0)) })
        let files = [g.video.compactMap{map[$0]},g.audio.compactMap{map[$0]}]
        do {
            try await Task.detached {
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                defer { try? FileManager.default.removeItem(at:folder) }
                let composition = AVMutableComposition()
                for i in files.indices where !files[i].isEmpty {
                    let temp = folder.appendingPathComponent("track\(i).mp4")
                    try joinTrack(files[i],temp)
                    let asset = AVURLAsset(url:temp)
                    let type:AVMediaType = i == 0 ? .video : .audio
                    guard let track = try await asset.loadTracks(withMediaType:type).first, let target = composition.addMutableTrack(withMediaType:type,preferredTrackID:kCMPersistentTrackID_Invalid) else { throw Failure("مسار غير قابل للدمج") }
                    try target.insertTimeRange(try await track.load(.timeRange),of:track,at:.zero)
                    if i == 0 { target.preferredTransform = try await track.load(.preferredTransform) }
                }
                guard let session = AVAssetExportSession(asset:composition,presetName:AVAssetExportPresetPassthrough) else { throw Failure("تعذر بدء التصدير") }
                let output = folder.appendingPathComponent("output.mp4")
                session.outputURL = output; session.outputFileType = .mp4
                await session.export()
                guard session.status == .completed else { throw session.error ?? Failure("تعذر تصدير MP4") }
                try FileManager.default.moveItem(at:output,to:dest)
            }.value
            message = "تم حفظ MP4"
        } catch { message = error.localizedDescription }
    }
}
