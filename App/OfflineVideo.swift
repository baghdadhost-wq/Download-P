import AVFoundation
import AVKit
import SwiftUI

struct OfflineStream: Identifiable, Codable {
    var id = UUID()
    var url: URL
    var bitrate: Int
    var location: String?
    var progress = 0.0
    var error: String?
}

/// AVFoundation manages HLS variant selection and the playable offline asset package.
final class OfflineVideo: NSObject, ObservableObject, AVAssetDownloadDelegate {
    static let shared = OfflineVideo()
    static let identifier = "com.baghdadhost.DownloadP.hls"
    @Published var streams = [OfflineStream]()
    var finished: (() -> Void)?
    private var drained = false
    private lazy var session = AVAssetDownloadURLSession(configuration:.background(withIdentifier:Self.identifier),assetDownloadDelegate:self,delegateQueue:.main)
    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey:"offlineStreams"), let saved = try? JSONDecoder().decode([OfflineStream].self,from:data) { streams = saved }
        session.getAllTasks { tasks in
            let existing = Set(tasks.compactMap { $0.taskDescription })
            DispatchQueue.main.async {
                for i in self.streams.indices where self.streams[i].location == nil && self.streams[i].error == nil && !existing.contains(self.streams[i].id.uuidString) {
                    self.streams[i].error = "أعد إضافة البث لاستئنافه"
                }
                self.save()
            }
        }
    }
    func save() { if let data = try? JSONEncoder().encode(streams) { UserDefaults.standard.set(data,forKey:"offlineStreams") } }
    func add(_ url:URL, bitrate:Int) {
        let stream = OfflineStream(url:url,bitrate:bitrate)
        let asset = AVURLAsset(url:url)
        let options:[String:Any] = bitrate > 0 ? [AVAssetDownloadTaskMinimumRequiredMediaBitrateKey:bitrate] : [:]
        guard let task = session.makeAssetDownloadTask(asset:asset,assetTitle:url.lastPathComponent,assetArtworkData:nil,options:options) else { Transfers.shared.notice = "تعذر إنشاء مهمة HLS"; return }
        streams.append(stream); save()
        task.taskDescription = stream.id.uuidString; task.resume()
    }
    private func index(_ task:URLSessionTask)->Int? { streams.firstIndex { $0.id.uuidString == task.taskDescription } }
    func urlSession(_ session: URLSession, assetDownloadTask: AVAssetDownloadTask, didLoad timeRange: CMTimeRange, totalTimeRangesLoaded loadedTimeRanges: [NSValue], timeRangeExpectedToLoad: CMTimeRange) {
        guard let i = index(assetDownloadTask), timeRangeExpectedToLoad.duration.seconds > 0 else { return }
        streams[i].progress = min(1,loadedTimeRanges.reduce(0){ $0+$1.timeRangeValue.duration.seconds }/timeRangeExpectedToLoad.duration.seconds)
    }
    func urlSession(_ session:URLSession, assetDownloadTask:AVAssetDownloadTask, didFinishDownloadingTo location:URL) {
        guard let i = index(assetDownloadTask) else { return }
        let home = NSHomeDirectory()+"/"
        guard location.path.hasPrefix(home) else { streams[i].error = "تعذر تحديد مسار الوسائط"; save(); return }
        streams[i].location = String(location.path.dropFirst(home.count)); streams[i].progress = 1; save()
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let i = index(task), let error { streams[i].error = error.localizedDescription; streams[i].location = nil; save() }
    }
    func urlSessionDidFinishEvents(forBackgroundURLSession session:URLSession) { drained = true; finishEvents() }
    func finishEvents() { if drained, let finished { self.finished = nil; drained = false; finished() } }
}
struct MediaScreen: View {
    @StateObject var media = OfflineVideo.shared
    @State private var raw = ""
    @State private var bitrate = 0
    @State private var player: AVPlayer?
    var body: some View {
        NavigationStack {
            Form {
                NavigationLink("DASH · MP4") { DashScreen() }
                Section("تنزيل HLS") {
                    TextField("https://…/playlist.m3u8",text:$raw).textInputAutocapitalization(.never).keyboardType(.URL)
                    Picker("معدل البت المطلوب",selection:$bitrate) {
                        Text("تلقائي").tag(0)
                        ForEach([1,3,5,8],id:\.self) { Text("\($0) Mbps").tag($0*1000000) }
                    }
                    Button("تنزيل البث") { if let url = URL(string:raw), ["https","http"].contains(url.scheme ?? ""),url.host != nil { media.add(url,bitrate:bitrate); raw = "" } }
                }
                ForEach(media.streams) { s in
                    VStack(alignment:.leading) {
                        Text(s.url.lastPathComponent)
                        if let message = s.error { Text(message).font(.caption) }
                        else if let path = s.location {
                            Button("تشغيل دون إنترنت") { player = AVPlayer(url:URL(fileURLWithPath:NSHomeDirectory()).appendingPathComponent(path)); player?.play() }
                        } else { ProgressView(value:s.progress) }
                    }
                }
                if let player { VideoPlayer(player:player).frame(minHeight:200) }
            }.navigationTitle("الوسائط")
        }
    }
}
