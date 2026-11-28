import UIKit
import UniformTypeIdentifiers

final class ShareController:UIViewController {
    private let message = UILabel()
    private let button = UIButton(type:.system)
    private var urls = Set<URL>()
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        message.numberOfLines = 0
        message.text = "قراءة الروابط…"
        button.setTitle("إضافة إلى Download P",for:.normal)
        button.isEnabled = false
        button.addTarget(self,action:#selector(save),for:.touchUpInside)
        let cancel = UIButton(type:.system)
        cancel.setTitle("إغلاق",for:.normal); cancel.addTarget(self,action:#selector(close),for:.touchUpInside)
        let stack = UIStackView(arrangedSubviews:[message,button,cancel])
        stack.axis = .vertical;stack.spacing = 15;stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([stack.centerYAnchor.constraint(equalTo:view.centerYAnchor),stack.leadingAnchor.constraint(equalTo:view.layoutMarginsGuide.leadingAnchor),stack.trailingAnchor.constraint(equalTo:view.layoutMarginsGuide.trailingAnchor)])
        load()
    }
    func load() {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap{$0.attachments ?? []}
        let group = DispatchGroup()
        for p in providers {
            let type = p.hasItemConformingToTypeIdentifier(UTType.url.identifier) ? UTType.url.identifier : UTType.plainText.identifier
            guard p.hasItemConformingToTypeIdentifier(type) else { continue }
            group.enter()
            p.loadItem(forTypeIdentifier:type,options:nil) { value,_ in
                let items:[URL]
                if let url = value as? URL { items = [url] }
                else { items = (value as? String ?? "").split(whereSeparator:{$0.isWhitespace}).compactMap{URL(string:String($0))} }
                DispatchQueue.main.async {
                    self.urls.formUnion(items.filter{["https","http"].contains($0.scheme ?? "") && $0.host != nil});group.leave()
                }
            }
        }
        group.notify(queue:.main) { self.button.isEnabled = !self.urls.isEmpty;self.message.text = self.urls.isEmpty ? "لا يوجد رابط ملف" : "سيضاف \(self.urls.count) من الروابط عند فتح Download P." }
    }
    @objc func save() {
        do { for url in urls { try ShareInbox.submit(url) };close() } catch { message.text = error.localizedDescription }
    }
    @objc func close() { extensionContext?.completeRequest(returningItems:nil) }
}
