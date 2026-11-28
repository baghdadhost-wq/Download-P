import SwiftUI
import WebKit

private final class MediaLinkHandler:NSObject,WKScriptMessageHandler {
    weak var owner:BrowserModel?
    func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage) {
        guard let raw = message.body as? String,let url = URL(string:raw),owner?.valid(url) == true else { return }
        owner?.suggested = url
    }
}
final class BrowserModel: NSObject, ObservableObject, WKNavigationDelegate {
    let web = WKWebView()
    @Published var dash:URL?
    @Published var suggested:URL?
    @Published var links = [URL]()
    @Published var address = ""
    @Published var message = ""
    var capture: ((URL)->Void)?
    override init() {
        super.init()
        let handler = MediaLinkHandler()
        handler.owner = self
        let content = web.configuration.userContentController
        content.add(handler,name:"mediaLink")
        content.addUserScript(WKUserScript(source:"""
        (() => {
          const buttons = new WeakMap();
          function update() {
            for (const el of document.querySelectorAll('video,audio')) {
              const direct = el.currentSrc || el.src;
              const src = /^https?:/i.test(direct) ? direct : performance.getEntriesByType("resource").map(r=>r.name).reverse().find(x=>/[.](m3u8|mpd)(?:[?#]|$)/i.test(x));
              if (!src || !/^https?:/i.test(src)) continue;
              let b = buttons.get(el);
              if (!b) {
                b = document.createElement('button'); b.textContent = '⬇ Download P';
                Object.assign(b.style,{position:'fixed',zIndex:2147483646,border:'none',borderRadius:'7px',background:'#12577a',color:'white',padding:'6px'});
                b.onclick = e => { if (e.isTrusted) window.webkit.messageHandlers.mediaLink.postMessage(b.dataset.downloadUrl) };
                document.body.append(b); buttons.set(el,b);
              }
              b.dataset.downloadUrl = src;
              const rect = el.getBoundingClientRect();
              b.style.display = rect.width > 64 && rect.height > 16 && rect.bottom > 0 && rect.top < innerHeight ? 'block':'none';
              b.style.top = Math.max(0,rect.top+6)+'px'; b.style.left = Math.max(0,rect.left+6)+'px';
            }
          }
          document.addEventListener('play',update,true);addEventListener('scroll',update,{passive:true});addEventListener('resize',update);
          new MutationObserver(records=>{ if(records.some(r=>r.addedNodes.length||r.removedNodes.length))requestAnimationFrame(update) }).observe(document.documentElement,{childList:true,subtree:true});
          update();
        })();
        """,injectionTime:.atDocumentEnd,forMainFrameOnly:true))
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
    func excluded(_ u:URL)->Bool {
        let patterns = (UserDefaults.standard.string(forKey:"excludeLinks") ?? "").split(separator:",").map{$0.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()}.filter{!$0.isEmpty}
        return patterns.contains(where:{u.absoluteString.lowercased().contains($0)})
    }
    func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping (WKNavigationActionPolicy)->Void) {
        let extensions = (UserDefaults.standard.string(forKey:"captureTypes") ?? "zip,pdf,gguf,safetensors,mp4,m4a,mp3").lowercased().split(separator:",").map{$0.trimmingCharacters(in:.whitespaces)}
        if action.navigationType == .linkActivated,let u = action.request.url,valid(u),!excluded(u),extensions.contains(u.pathExtension.lowercased()) {
            decisionHandler(.cancel);capture?(u)
        } else {decisionHandler(.allow)}
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy)->Void) {
        let response = navigationResponse.response as? HTTPURLResponse
        let attachment = response?.value(forHTTPHeaderField:"Content-Disposition")?.lowercased().hasPrefix("attachment") == true
        if navigationResponse.isForMainFrame, (attachment || !navigationResponse.canShowMIMEType),
           let url = response?.url, valid(url), !excluded(url) {
            decisionHandler(.cancel); capture?(url)
        } else { decisionHandler(.allow) }
    }
    func scan() {
        let page = web.url
        web.evaluateJavaScript("""
        Array.from(new Set(Array.from(document.querySelectorAll('video,audio,source,a[href],img[src]'))
          .flatMap(e => [e.currentSrc,e.src,e.href]).concat(performance.getEntriesByType("resource").map(r=>r.name).filter(x=>/[.](m3u8|mpd|mp4|webm|mp3|m4a)(?:[?#]|$)/i.test(x))).filter(x => x && /^https?:/i.test(x)))).slice(0,2000)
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
                if url.pathExtension.lowercased() == "mpd" { self.dash = url;return }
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
        .sheet(isPresented:Binding(get:{model.dash != nil},set:{if !$0 { model.dash = nil }})) { NavigationStack { DashScreen(initialURL:model.dash) } }
        .confirmationDialog("تنزيل الوسائط",isPresented:Binding(get:{model.suggested != nil},set:{if !$0 {model.suggested = nil}}),presenting:model.suggested) { u in
            Button("تنزيل") {model.download(u)}
        } message:{u in Text(u.lastPathComponent)}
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
