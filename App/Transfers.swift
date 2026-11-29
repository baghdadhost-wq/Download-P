import Foundation
import Combine
import DownloadPCore
import CryptoKit
import UserNotifications
import OSLog

struct Transfer: Codable, Identifiable {
    typealias State = TransferState
    var id = UUID()
    var url: URL
    var name: String
    var queue: String
    var state = State.queued
    var adaptiveRanges: Bool?
    var lanes: Int
    var total: Int64 = -1
    var validator: String?
    var pieces = [Piece]()
    var cursor: Int64 = 0
    var parallel = false
    var error: String?
    var expectedHash: String?
    var digest: String?
    var created = Date()
    var earliest = Date.distantPast
    var cellular = true
    var customCategory: String?
    var modelPath: String?
    var inboxKey: UUID?
    var category: String {
        if let customCategory { return customCategory }
        switch (name as NSString).pathExtension.lowercased() {
        case "mp4","mov","webm","m4v": return "Video"
        case "mp3","wav","flac","m4a": return "Audio"
        case "gguf","safetensors": return "Models"
        case "pdf","docx","txt","epub": return "Documents"
        default: return "Other"
        }
    }
}

final class Transfers: NSObject, ObservableObject, URLSessionDownloadDelegate {
    static let shared = Transfers()
    static let identifier = "com.baghdadhost.DownloadP.transfers"
    let fm: FileManager
    let root: URL
    let library: URL
    private let manifest: ManifestStore<Transfer>
    private let makeConfiguration: () -> URLSessionConfiguration
    @Published var jobs = [Transfer]()
    @Published var bytes = [UUID:Int64]()
    @Published var rates = [UUID:Double]()
    @Published var notice: String?
    var backgroundFinished: (() -> Void)?
    private let logger = Logger(subsystem:"com.baghdadhost.DownloadP",category:"transfers")
    private var recentDiagnostics = [TransferDiagnostic]()
    var diagnosticExport: String {
        guard let data = try? JSONEncoder().encode(recentDiagnostics) else { return "[]" }
        return String(decoding:data,as:UTF8.self)
    }
    private func record(_ event: TransferDiagnostic.Event, jobID: UUID, error: Error? = nil) {
        let record = TransferDiagnostic(jobID:jobID,event:event,error:error.map { $0 as NSError })
        recentDiagnostics.append(record)
        if recentDiagnostics.count > 128 { recentDiagnostics.removeFirst(recentDiagnostics.count-128) }
        guard let data = try? JSONEncoder().encode(record) else { return }
        let line = String(decoding:data,as:UTF8.self)
        if event == .failed { logger.error("\(line, privacy: .public)") }
        else { logger.info("\(line, privacy: .public)") }
    }
    private var ready = false
    private var timer: Timer?
    private var rateSlot = Date.distantPast
    private var active = [UUID:URLSessionDownloadTask]()
    private var awaitingResume = Set<UUID>()
    private var samples = [UUID:(Date,Int64)]()
    private let assembly = DispatchQueue(label: "DownloadP.merge", qos: .utility)
    private var merging = Set<UUID>()
    private lazy var session: URLSession = {
        let c = makeConfiguration()
        c.httpMaximumConnectionsPerHost = 32
        let prefs = UserDefaults.standard
        let mode = prefs.integer(forKey:"proxyMode"), port = prefs.integer(forKey:"proxyPort")
        if mode != 0, let host = prefs.string(forKey:"proxyHost"), !host.isEmpty, (1...65535).contains(port) {
            c.connectionProxyDictionary = mode == 2 ? ["SOCKSEnable":1,"SOCKSProxy":host,"SOCKSPort":port] : ["HTTPEnable":1,"HTTPProxy":host,"HTTPPort":port,"HTTPSEnable":1,"HTTPSProxy":host,"HTTPSPort":port]
        }
        c.sessionSendsLaunchEvents = true
        c.isDiscretionary = false
        return URLSession(configuration: c, delegate: self, delegateQueue: .main)
    }()
    override convenience init() {
        let fm = FileManager.default
        let support = fm.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
        let documents = fm.urls(for:.documentDirectory,in:.userDomainMask)[0]
        // These two system directories are distinct file URLs on iOS.
        let directories = try! TransferDirectories(applicationSupport:support,documents:documents)
        self.init(directories:directories,fileManager:fm,configuration:{
            URLSessionConfiguration.background(withIdentifier:Transfers.identifier)
        })
    }

    init(directories:TransferDirectories, fileManager:FileManager, configuration:@escaping () -> URLSessionConfiguration) {
        self.fm = fileManager
        self.root = directories.parts
        self.library = directories.downloads
        self.manifest = ManifestStore(directory:directories.parts,files:fileManager)
        self.makeConfiguration = configuration
        super.init()
        do {
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
            jobs = try manifest.load()
            if !jobs.isEmpty {
                for i in jobs.indices where jobs[i].state != .done {
                    for k in jobs[i].pieces.indices where jobs[i].pieces[k].complete {
                        let p = jobs[i].pieces[k]
                        let stored = (try? fm.attributesOfItem(atPath:part(p.id).path)[.size]) as? NSNumber
                        if stored?.int64Value != p.end-p.start+1 {
                            jobs[i].pieces[k].complete = false
                            if !jobs[i].parallel { jobs[i].pieces[k].end = -1 }
                        }
                    }
                }
            }
            var partsFolder = root
            var properties = URLResourceValues(); properties.isExcludedFromBackup = true
            try? partsFolder.setResourceValues(properties)
        } catch { notice = error.localizedDescription; return }
        session.getAllTasks { tasks in
            DispatchQueue.main.async {
                for case let task as URLSessionDownloadTask in tasks {
                    guard let key = task.taskDescription.flatMap(UUID.init(uuidString:)),
                          let i = self.owner(key), self.jobs[i].state == .running,
                          self.active[key] == nil else { task.cancel(); continue }
                    self.active[key] = task
                    if task.state == .suspended { task.resume() }
                }
                self.timer = Timer.scheduledTimer(withTimeInterval:30,repeats:true) { [weak self] _ in self?.applyWindows(); Task { @MainActor in SyncSources.shared.due() } }
                self.ready = true
                self.pump()
            }
        }
    }
    func file(_ j: Transfer) -> URL {
        if let path = j.modelPath { return library.appendingPathComponent("HuggingFace").appendingPathComponent(path) }
        return library.appendingPathComponent(j.category).appendingPathComponent(j.id.uuidString).appendingPathComponent(j.name)
    }
    private func part(_ p: UUID) -> URL { root.appendingPathComponent(p.uuidString) }
    @discardableResult private func save() -> Bool {
        do {
            try manifest.save(jobs)
            return true
        } catch { notice = error.localizedDescription; return false }
    }
    @discardableResult func add(_ urls: [URL], queue: String, lanes: Int, date: Date, cellular: Bool, hash: String? = nil, inboxKey:UUID? = nil, adaptiveRanges:Bool = false) -> [UUID] {
        var added = [UUID]()
        for url in urls where ["https","http"].contains(url.scheme?.lowercased() ?? "") && url.host != nil {
            let leaf = url.lastPathComponent
            let name = ["",".","..","/"].contains(leaf) || leaf.contains("/") ? "download" : leaf
            var j = Transfer(url: url, name: name, queue: queue, lanes: min(32,max(1,lanes)))
            let path = url.pathComponents.filter { $0 != "/" }
            if url.host?.lowercased() == "huggingface.co", path.count >= 5, path[2] == "resolve",
               path[3].count == 40, path[3].allSatisfy(\.isHexDigit),
               path.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." && !$0.contains("/") && !$0.contains("\\") }) {
                j.modelPath = ([path[0],path[1],path[3]] + Array(path.dropFirst(4))).joined(separator:"/")
            }
            j.adaptiveRanges = adaptiveRanges
            j.earliest = date
            j.cellular = cellular
            if UserDefaults.standard.bool(forKey:"semantic"),j.category == "Other" { j.customCategory = SemanticCategory.guess(name) }
            j.expectedHash = hash
            j.inboxKey = inboxKey
            jobs.append(j); added.append(j.id); record(.queued,jobID:j.id)
        }
        if save() { pump() }; return added
    }
    func importShares() {
        guard let inbox = try? ShareInbox.folder(), let files = try? fm.contentsOfDirectory(at:inbox,includingPropertiesForKeys:nil) else { return }
        for path in files where path.pathExtension == "json" {
            guard let data = try? Data(contentsOf:path), let item = try? JSONDecoder().decode(InboxItem.self,from:data) else { continue }
            if !jobs.contains(where:{$0.inboxKey == item.id}) { add([item.url],queue:"Shared",lanes:4,date:.now,cellular:true,inboxKey:item.id) }
            if save() { try? fm.removeItem(at:path) }
        }
    }
    private func owner(_ p: UUID) -> Int? { jobs.firstIndex { j in j.pieces.contains { $0.id == p && !$0.complete } } }
    func received(_ j: Transfer) -> Int64 {
        if j.state == .done { return j.total }
        return j.pieces.reduce(0) { $0 + ($1.complete ? $1.end - $1.start + 1 : bytes[$1.id,default:0]) }
    }
    func pause(_ id: UUID) {
        guard let i = jobs.firstIndex(where: { $0.id == id }), !merging.contains(id), jobs[i].state.move(to:.paused) else { return }
        record(.paused,jobID:id)
        cancelPending(i,keepResume:true)
        save(); pump()
    }
    private func resumeFile(_ id:UUID)->URL { root.appendingPathComponent(id.uuidString+".resume") }
    private func cancelPending(_ i: Int, keepResume:Bool = false) {
        for k in jobs[i].pieces.indices where !jobs[i].pieces[k].complete {
            let old = jobs[i].pieces[k].invalidateLease()
            let newKey = jobs[i].pieces[k].id
            let running = active.removeValue(forKey:old)
            if keepResume, jobs[i].pieces[k].end < 0, let running {
                awaitingResume.insert(newKey)
                running.cancel(byProducingResumeData:{ data in
                    DispatchQueue.main.async {
                        if let data, self.owner(newKey) != nil { try? data.write(to:self.resumeFile(newKey),options:.atomic) }
                        self.awaitingResume.remove(newKey); self.pump()
                    }
                })
            } else { running?.cancel() }
            try? fm.removeItem(at:resumeFile(old))
            bytes.removeValue(forKey: old)
            rates.removeValue(forKey: old)
            samples.removeValue(forKey: old)
        }
    }
    func resume(_ id: UUID, replacement: URL? = nil) {
        guard let i = jobs.firstIndex(where: { $0.id == id }), jobs[i].state.move(to:.queued) else { return }
        if let replacement, replacement != jobs[i].url {
            cancelPending(i)
            jobs[i].url = replacement
        }
        if jobs[i].error == "File size or SHA-256 mismatch" {
            for old in jobs[i].pieces { try? fm.removeItem(at:part(old.id)) }
            jobs[i].pieces = []; jobs[i].parallel = false; jobs[i].cursor = 0; jobs[i].total = -1
        }
        jobs[i].error = nil
        record(.resumed,jobID:id)
        for k in jobs[i].pieces.indices { jobs[i].pieces[k].failures = 0 }
        if save() { pump() }
    }
    func move(_ id: UUID, queue: String) {
        if let i = jobs.firstIndex(where: { $0.id == id }) { jobs[i].queue = queue; save(); pump() }
    }
    func organize(_ id:UUID,name:String,category:String) {
        guard let i = jobs.firstIndex(where:{$0.id == id}),jobs[i].state == .done else { return }
        let valid = [name,category].allSatisfy { !$0.isEmpty && $0 != "." && $0 != ".." && !$0.contains("/") }
        guard valid else { notice = "اختر اسم ملف وتصنيفا صالحين"; return }
        let old = file(jobs[i])
        var updated = jobs[i]
        updated.name = name; updated.customCategory = category; updated.modelPath = nil
        let dest = file(updated)
        do {
            if old != dest {
                try fm.createDirectory(at:dest.deletingLastPathComponent(),withIntermediateDirectories:true)
                try fm.moveItem(at:old,to:dest)
            }
            jobs[i] = updated; save()
        } catch { notice = error.localizedDescription }
    }
    func prioritize(_ id: UUID) {
        if let i = jobs.firstIndex(where: { $0.id == id }) { let j = jobs.remove(at:i); jobs.insert(j, at:0); save(); pump() }
    }
    func applyWindows() {
        guard ready else { return }
        for i in jobs.indices where jobs[i].state == .running && !merging.contains(jobs[i].id) && !Rules.open(jobs[i].queue,at:Date()) {
            if jobs[i].pieces.contains(where:{ !$0.complete && active[$0.id]?.state == .running && (active[$0.id]?.earliestBeginDate ?? .distantPast) < Date() }) {
                cancelPending(i)
            }
        }
        pump()
    }
    private func book(_ bytes:Int64, after start:Date, defaults:UserDefaults = .standard)->Date {
        var slot = start
        let cap = min(1048576,max(0,defaults.integer(forKey:"quotaMiB")))*1048576
        if cap > 0 {
            var day = Calendar.current.startOfDay(for:start)
            var key = "quota."+String(Int(day.timeIntervalSince1970))
            var used = defaults.integer(forKey:key)
            while used > 0 && Int64(used)+bytes > Int64(cap) {
                guard let next = Calendar.current.date(byAdding:.day,value:1,to:day) else { break }
                day = next; key = "quota."+String(Int(day.timeIntervalSince1970)); used = defaults.integer(forKey:key)
            }
            defaults.set(used+Int(bytes),forKey:key); slot = max(slot,day)
        }
        let rate = min(1048576,max(0,defaults.integer(forKey:"rateKiB")))
        if rate > 0 {
            slot = max(slot,rateSlot)
            rateSlot = slot.addingTimeInterval(Double(bytes)/Double(rate*1024))
        }
        return slot
    }
    func pump() {
        guard ready else { return }
        for i in jobs.indices {
            if jobs[i].state == .queued {
                let running = jobs.filter { $0.state == .running && $0.queue == jobs[i].queue }.count
                guard running < max(1,UserDefaults.standard.integer(forKey:"limit."+jobs[i].queue)) else { continue }
                guard jobs[i].state.move(to:.running) else { continue }
            }
            guard jobs[i].state == .running else { continue }
            if jobs[i].pieces.isEmpty && !jobs[i].parallel { jobs[i].pieces = [Piece(start:0,end:-2)] }
            if jobs[i].parallel {
                let inFlight = jobs[i].pieces.filter { !$0.complete }.count
                for _ in 0..<max(0,jobs[i].lanes-inFlight) where jobs[i].cursor < jobs[i].total {
                    let j = jobs[i]
                    let quota = Int64(min(1048576,max(0,UserDefaults.standard.integer(forKey:"quotaMiB"))))*1048576
                    guard let next = RangePlanner.next(cursor:j.cursor,total:j.total,lanes:j.lanes,budget:quota) else {
                        fail(i,Failure("Invalid range allocation")); break
                    }
                    jobs[i].pieces.append(next)
                    jobs[i].cursor = next.end + 1
                }
            }
            guard jobs[i].state == .running else { continue }
            let pending = jobs[i].pieces.filter { !$0.complete }
            if pending.isEmpty && merging.contains(jobs[i].id) { continue }
            guard save() else { return }
            if pending.isEmpty { merge(i); continue }
            for piece in pending where active[piece.id] == nil && !awaitingResume.contains(piece.id) {
                var req = URLRequest(url:jobs[i].url)
                req.allowsCellularAccess = jobs[i].cellular
                req.setValue("identity", forHTTPHeaderField:"Accept-Encoding")
                if let agent = UserDefaults.standard.string(forKey:"agent"), !agent.isEmpty { req.setValue(agent,forHTTPHeaderField:"User-Agent") }
                if piece.end == -2 && jobs[i].lanes > 1 { req.setValue("bytes=0-0", forHTTPHeaderField:"Range") }
                if piece.end >= 0 {
                    req.setValue("bytes=\(piece.start)-\(piece.end)", forHTTPHeaderField:"Range")
                    req.setValue(jobs[i].validator, forHTTPHeaderField:"If-Range")
                }
                let task:URLSessionDownloadTask
                if piece.end < 0,let resumeData = try? Data(contentsOf:resumeFile(piece.id)) {
                    task = session.downloadTask(withResumeData:resumeData)
                    try? fm.removeItem(at:resumeFile(piece.id))
                } else { task = session.downloadTask(with:req) }
                task.taskDescription = piece.id.uuidString
                let earliest = max(jobs[i].earliest,Date().addingTimeInterval(piece.failures == 0 ? 0 : pow(2,Double(piece.failures))))
                let slot = piece.end >= 0 ? book(piece.end-piece.start+1,after:earliest) : earliest
                let scheduled = Rules.nextOpening(jobs[i].queue,after:slot)
                if scheduled.timeIntervalSinceNow > 0.1 { task.earliestBeginDate = scheduled }
                active[piece.id] = task
                task.resume()
            }
        }
    }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData count: Int64, totalBytesWritten written: Int64, totalBytesExpectedToWrite expected: Int64) {
        guard let key = downloadTask.taskDescription.flatMap(UUID.init(uuidString:)), let i = owner(key) else { return }
        let now = Date()
        if let (when,old) = samples[key] {
            let elapsed = now.timeIntervalSince(when)
            guard elapsed >= 0.4 else { return }
            rates[key] = Double(max(0,written-old))/elapsed
        }
        samples[key] = (now,written)
        bytes[key] = written
        if !jobs[i].parallel && expected > 1 { jobs[i].total = expected }
    }
    func urlSession(_ session: URLSession, downloadTask task: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let key = task.taskDescription.flatMap(UUID.init(uuidString:)), let i = owner(key),
              let k = jobs[i].pieces.firstIndex(where: { $0.id == key }), let res = task.response as? HTTPURLResponse else { return }
        let p = jobs[i].pieces[k]
        do {
            let size = try fm.attributesOfItem(atPath: location.path)[.size] as? NSNumber
            guard let n = size?.int64Value else { throw Failure("Unknown file size") }
            let range = res.value(forHTTPHeaderField:"Content-Range") ?? ""
            let tag = res.value(forHTTPHeaderField:"ETag")
            if p.end == -2 && res.statusCode == 206 && range.hasPrefix("bytes 0-0/") && n == 1,
               let total = Int64(range.dropFirst(10)), total > 0 {
                jobs[i].total = total
                if let tag, tag.hasPrefix("\""), tag.hasSuffix("\"") {
                    jobs[i].parallel = true
                    jobs[i].validator = tag
                    jobs[i].cursor = 0
                    let prefs = UserDefaults.standard
                    let hasBudget = prefs.integer(forKey:"quotaMiB") > 0 || prefs.integer(forKey:"rateKiB") > 0
                    if jobs[i].adaptiveRanges != true && !hasBudget {
                        jobs[i].pieces = RangePlanner.backgroundBatch(total:total,lanes:jobs[i].lanes)
                        jobs[i].cursor = total
                    } else { jobs[i].pieces = [] }
                } else { jobs[i].pieces = [Piece(start:0,end:-1)] }
            } else if p.end < 0 && res.statusCode == 200 {
                jobs[i].total = n
                jobs[i].pieces[k].end = n-1
                try stage(location,key)
                jobs[i].pieces[k].complete = true
            } else if p.end >= 0 && res.statusCode == 206 && range == "bytes \(p.start)-\(p.end)/\(jobs[i].total)" && n == p.end-p.start+1 && (tag == nil || tag == jobs[i].validator) {
                try stage(location,key)
                jobs[i].pieces[k].complete = true
            } else if (p.end >= 0 && res.statusCode == 200) || (p.end == -2 && res.statusCode == 416) {
                // The representation changed or the server rejects the probe. Restart as a single GET.
                cancelPending(i)
                for old in jobs[i].pieces where old.complete { try? fm.removeItem(at:part(old.id)) }
                jobs[i].pieces = [Piece(start:0,end:-1)]
                jobs[i].parallel = false
                jobs[i].total = -1
            } else {
                if [408,429,500,502,503,504].contains(res.statusCode), jobs[i].pieces[k].failures < 4 {
                    jobs[i].pieces[k].failures += 1
                } else { throw Failure("HTTP \(res.statusCode) · \(range)") }
            }
        } catch { fail(i,error) }
        clear(key); save(); pump()
    }
    private func stage(_ url: URL,_ key: UUID) throws {
        let dest = part(key)
        if fm.fileExists(atPath:dest.path) { try fm.removeItem(at:dest) }
        try fm.moveItem(at:url,to:dest)
    }
    private func clear(_ key: UUID) { active[key] = nil; bytes[key] = nil; rates[key] = nil; samples[key] = nil }
    private func fail(_ i: Int,_ error: Error) {
        guard jobs[i].state.move(to:.failed) else { return }
        record(.failed,jobID:jobs[i].id,error:error)
        let cause = error as NSError
        // Persist domain/code only for networking failures; request URLs can contain credentials.
        if cause.domain == NSURLErrorDomain || cause.domain == NSPOSIXErrorDomain {
            let underlying = cause.userInfo[NSUnderlyingErrorKey] as? NSError
            let detail = underlying.map { " (\($0.domain) \($0.code))" } ?? ""
            jobs[i].error = "\(cause.domain) \(cause.code)"+detail
        } else { jobs[i].error = error.localizedDescription }
        cancelPending(i)
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error, let key = task.taskDescription.flatMap(UUID.init(uuidString:)), let i = owner(key),
              let k = jobs[i].pieces.firstIndex(where: { $0.id == key }) else { return }
        clear(key)
        if jobs[i].pieces[k].end < 0,let data = (error as NSError).userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
            try? data.write(to:resumeFile(key),options:.atomic)
        }
        jobs[i].pieces[k].failures += 1
        if jobs[i].pieces[k].failures > 4 { fail(i,error) }
        save(); pump()
    }
    private func merge(_ i: Int) {
        let j = jobs[i]
        guard RangePlanner.completeCoverage(j.pieces,total:j.total) else {
            fail(i,Failure("Downloaded ranges do not cover this file exactly")); save(); return
        }
        guard merging.insert(j.id).inserted else { return }
        let dest = file(j)
        let files = j.pieces.sorted { $0.start < $1.start }.map { part($0.id) }
        assembly.async {
            let temp = dest.deletingLastPathComponent().appendingPathComponent(".partial-" + UUID().uuidString)
            defer { try? self.fm.removeItem(at:temp) }
            do {
                try self.fm.createDirectory(at:dest.deletingLastPathComponent(),withIntermediateDirectories:true)
                guard self.fm.createFile(atPath:temp.path,contents:nil) else { throw Failure("Cannot create file") }
                let out = try FileHandle(forWritingTo:temp)
                defer { try? out.close() }
                var sha = SHA256()
                var length: Int64 = 0
                for url in files {
                    let input = try FileHandle(forReadingFrom:url)
                    defer { try? input.close() }
                    while let data = try input.read(upToCount:1048576), !data.isEmpty {
                        sha.update(data:data); try out.write(contentsOf:data); length += Int64(data.count)
                    }
                }
                let digest = sha.finalize().map { String(format:"%02x",$0) }.joined()
                guard length == j.total, j.expectedHash == nil || j.expectedHash?.lowercased() == digest else { throw Failure("File size or SHA-256 mismatch") }
                try out.synchronize()
                if self.fm.fileExists(atPath:dest.path) { _ = try self.fm.replaceItemAt(dest,withItemAt:temp) }
                else { try self.fm.moveItem(at:temp,to:dest) }
                DispatchQueue.main.async {
                    guard let index = self.jobs.firstIndex(where: { $0.id == j.id }) else { return }
                    guard self.jobs[index].state.move(to:.done) else {
                        self.merging.remove(j.id); self.finishEvents(); return
                    }
                    self.record(.completed,jobID:j.id)
                    self.jobs[index].digest = digest
                    self.merging.remove(j.id)
                    if self.save() { for url in files { try? self.fm.removeItem(at:url) } }
                    if UserDefaults.standard.bool(forKey:"notify") {
                        let content = UNMutableNotificationContent()
                        content.title = "اكتمل التنزيل"; content.body = j.name
                        if UserDefaults.standard.object(forKey:"notificationSound") as? Bool ?? true { content.sound = .default }
                        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:j.id.uuidString,content:content,trigger:nil))
                    }
                    self.pump(); self.finishEvents()
                }
            } catch {
                DispatchQueue.main.async {
                    if let index = self.jobs.firstIndex(where: { $0.id == j.id }) { self.fail(index,error) }
                    self.merging.remove(j.id); self.save(); self.pump(); self.finishEvents()
                }
            }
        }
    }
    private var drained = false
    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let s = challenge.protectionSpace
        guard !s.isProxy(), s.protocol?.lowercased() == "https", challenge.previousFailureCount == 0,
              [NSURLAuthenticationMethodHTTPBasic,NSURLAuthenticationMethodHTTPDigest,NSURLAuthenticationMethodNTLM,NSURLAuthenticationMethodNegotiate].contains(s.authenticationMethod),
              let data = Vault.data("login."+s.host.lowercased()+".\(s.port)"),
              let login = try? JSONDecoder().decode(Login.self,from:data) else { completionHandler(.performDefaultHandling,nil); return }
        completionHandler(.useCredential,URLCredential(user:login.user,password:login.password,persistence:.forSession))
    }
    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        drained = true; finishEvents()
    }
    func finishEvents() {
        guard drained, merging.isEmpty, let action = backgroundFinished else { return }
        drained = false; backgroundFinished = nil; action()
    }
}

struct Failure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
