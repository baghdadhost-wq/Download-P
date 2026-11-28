import SwiftUI
import WebKit

final class BrowserModel: NSObject, ObservableObject, WKNavigationDelegate {
    let web = WKWebView()
    @Published var links = [URL]()
    @Published var address = ""
    @Published var message = ""
    var capture: ((URL)->Void)?
    override init() {
        super.init()
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = true
    }
    func go() {
        let raw = address.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !raw.isEmpty, let u = URL(string:raw.contains("://") ? raw : "https://"+raw), valid(u) else { return }
        web.load(URLRequest(url:u))
    }
    func valid(_ url: URL) -> Bool { ["http","https"].contains(url.scheme ?? "") && url.host != nil }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        address = webView.url?.absoluteString ?? address
        links = []
        scan()
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { message = error.localizedDescription }
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy)->Void) {
        let response = navigationResponse.response as? HTTPURLResponse
        let attachment = response?.value(forHTTPHeaderField:"Content-Disposition")?.lowercased().hasPrefix("attachment") == true
        if navigationResponse.isForMainFrame, (attachment || !navigationResponse.canShowMIMEType),
           let url = response?.url, valid(url) {
            decisionHandler(.cancel); capture?(url)
        } else { decisionHandler(.allow) }
    }
    func scan() {
        let page = web.url
        web.evaluateJavaScript("""
        Array.from(new Set(Array.from(document.querySelectorAll('video,audio,source,a[href],img[src]'))
          .flatMap(e => [e.currentSrc,e.src,e.href]).filter(x => x && /^https?:/i.test(x)))).slice(0,2000)
        """) { result,error in
            guard page == self.web.url else { return }
            if let strings = result as? [String] { self.links = strings.compactMap(URL.init(string:)) }
            if let error { self.message = error.localizedDescription }
        }
    }
    func download(_ url: URL) {
        web.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
            // Foundation applies domain, path, expiry and Secure rules on each request.
            for cookie in cookies { HTTPCookieStorage.shared.setCookie(cookie) }
            DispatchQueue.main.async {
                if url.pathExtension.lowercased() == "m3u8" { OfflineVideo.shared.add(url,bitrate:0) }
                else { Transfers.shared.add([url],queue:"Browser",lanes:4,date:.now,cellular:true) }
                self.message = "تمت إضافة الرابط إلى التنزيلات"
            }
        }
    }
}
private struct PageView: UIViewRepresentable {
    let web:WKWebView
    func makeUIView(context:Context)->WKWebView { web }
    func updateUIView(_ view:WKWebView,context:Context) {}
}
struct BrowserScreen: View {
    @StateObject private var model = BrowserModel()
    @State private var show = false
    @State private var selected = Set<URL>()
    var body: some View {
        VStack {
            HStack {
                Button { model.web.goBack() } label: { Image(systemName:"chevron.backward") }
                TextField("عنوان الموقع",text:$model.address).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().onSubmit { model.go() }
                Button("فتح") { model.go() }
            }.padding(.horizontal)
            PageView(web:model.web).overlay(alignment:.bottomTrailing) {
                Button { model.scan(); selected = []; show = true } label: {
                    Label("روابط الصفحة",systemImage:"arrow.down.circle.fill").padding(10)
                }.buttonStyle(.borderedProminent).padding()
            }
        }.onAppear { model.capture = { [weak model] url in model?.download(url) } }
        .sheet(isPresented:$show) {
            NavigationStack {
                List(model.links,id:\.self) { link in
                    Button {
                        if !selected.insert(link).inserted { selected.remove(link) }
                    } label: {
                        HStack { Image(systemName:selected.contains(link) ? "checkmark.circle.fill" : "circle"); Text(link.absoluteString).font(.caption).lineLimit(3) }
                    }
                }.navigationTitle("روابط الصفحة").toolbar {
                    Button("تنزيل (\(selected.count))") { for link in selected { model.download(link) }; show = false }.disabled(selected.isEmpty)
                    Button("إغلاق") { show = false }
                }
            }
        }.alert("المتصفح",isPresented:Binding(get:{!model.message.isEmpty},set:{if !$0 { model.message = "" }})) { Button("حسنا") {} } message:{Text(model.message)}
    }
}
