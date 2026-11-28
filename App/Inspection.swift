import SwiftUI
import Darwin
import UserNotifications

private struct ZipEntry:Identifiable {
    var id:Int
    var name:String
    var size:UInt32
}
private enum ZipDirectory {
    static func read(_ url:URL) async throws ->[ZipEntry] {
        func range(_ header:String,_ max:Int) async throws ->(Data,Int64,Int64) {
            var req = URLRequest(url:url)
            req.setValue(header,forHTTPHeaderField:"Range"); req.setValue("identity",forHTTPHeaderField:"Accept-Encoding")
            let (bytes,response) = try await URLSession.shared.bytes(for:req)
            guard let r = response as? HTTPURLResponse,r.statusCode == 206,let field = r.value(forHTTPHeaderField:"Content-Range"),field.hasPrefix("bytes ") else { throw Failure("الخادم لا يدعم قراءة جزء من الأرشيف") }
            let bounds = field.dropFirst(6).split(whereSeparator:{ $0 == "-" || $0 == "/" }).compactMap{Int64($0)}
            guard bounds.count == 3,bounds[0] >= 0,bounds[1] < bounds[2],bounds[1] >= bounds[0],bounds[1]-bounds[0] < Int64(max) else { throw Failure("نطاق غير صالح") }
            var data = Data(); for try await byte in bytes { guard data.count < max else { throw Failure("الفهرس كبير") };data.append(byte) }
            guard Int64(data.count) == bounds[1]-bounds[0]+1 else { throw Failure("الفهرس غير مكتمل") }
            return (data,bounds[0],bounds[2])
        }
        func value(_ d:Data,_ pos:Int,_ length:Int)->Int { (0..<length).reduce(0){ $0 | Int(d[pos+$1]) << ($1*8) } }
        let (tail,base,total) = try await range("bytes=-65557",65557)
        guard tail.count >= 22, let end = stride(from:tail.count-22,through:0,by:-1).first(where:{value(tail,$0,4)==0x06054b50 && $0+22+value(tail,$0+20,2)==tail.count}),
              value(tail,end+4,4)==0 else { throw Failure("يتطلب أرشيف ZIP عادي أحادي القرص") }
        let length = value(tail,end+12,4), offset = value(tail,end+16,4), count = value(tail,end+10,2)
        guard count != 65535,length <= 8388608,Int64(offset+length)<=total else { throw Failure("الفهرس كبير أو يتطلب ZIP64") }
        if count == 0 { return [] }
        guard length > 0 else { throw Failure("فهرس غير صالح") }
        let central:Data
        if Int64(offset)>=base { let start = offset-Int(base); central = tail.subdata(in:start..<(start+length)) }
        else {
            let (chunk,found,size) = try await range("bytes=\(offset)-\(offset+length-1)",length)
            guard found == offset,size == total,chunk.count == length else { throw Failure("تغير الأرشيف") }; central = chunk
        }
        var cursor = 0
        var entries = [ZipEntry]()
        for i in 0..<count {
            guard cursor+46<=central.count,value(central,cursor,4)==0x02014b50 else { throw Failure("فهرس ZIP غير صالح") }
            let nameSize = value(central,cursor+28,2),next = cursor+46+nameSize+value(central,cursor+30,2)+value(central,cursor+32,2)
            guard next<=central.count else { throw Failure("فهرس ZIP غير مكتمل") }
            let name = String(decoding:central[(cursor+46)..<(cursor+46+nameSize)],as:UTF8.self)
            entries.append(ZipEntry(id:i,name:name,size:UInt32(value(central,cursor+24,4))))
            cursor = next
        }
        return entries
    }
}
struct ZipPreview:View {
    let url:URL
    @State private var entries = [ZipEntry]()
    @State private var info = ""
    @State private var busy = true
    var body:some View {
        List {
            if busy { ProgressView() }
            if !info.isEmpty { Text(info) }
            ForEach(entries) { e in LabeledContent(e.name,value:sizeString(Int64(e.size))) }
        }.navigationTitle("محتويات ZIP").task {
            defer { busy = false }
            do { entries = try await ZipDirectory.read(url); if entries.isEmpty { info = "الأرشيف فارغ" } }
            catch { info = error.localizedDescription }
        }
    }
}
private func memoryUse()->UInt64 {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout.size(ofValue:info)/MemoryLayout<integer_t>.size)
    let kr = withUnsafeMutablePointer(to:&info){ $0.withMemoryRebound(to:integer_t.self,capacity:Int(count)){ task_info(mach_task_self_,task_flavor_t(MACH_TASK_BASIC_INFO),$0,&count) } }
    return kr == KERN_SUCCESS ? info.resident_size : 0
}
private func cpuTime()->Double {
    var usage = rusage()
    guard getrusage(RUSAGE_SELF,&usage) == 0 else { return 0 }
    return Double(usage.ru_utime.tv_sec+usage.ru_stime.tv_sec)+Double(usage.ru_utime.tv_usec+usage.ru_stime.tv_usec)/1e6
}
struct NetworkSettings:View {
    @AppStorage("proxyMode") var mode = 0
    @AppStorage("proxyHost") var host = ""
    @AppStorage("proxyPort") var port = 8080
    @AppStorage("notify") var notify = false
    @AppStorage("notificationSound") var sound = true
    @ObservedObject var store = Transfers.shared
    @State private var oldCPU = cpuTime()
    @State private var clock = Date()
    @State private var cpu:Double = 0
    @State private var ram:UInt64 = 0
    var body:some View {
        Form {
            Section("البروكسي لجلسة التنزيل التالية") {
                Picker("النوع",selection:$mode) { Text("النظام").tag(0);Text("HTTP").tag(1);Text("SOCKS").tag(2) }
                if mode != 0 {
                    TextField("المضيف",text:$host).textInputAutocapitalization(.never)
                    TextField("المنفذ",value:$port,format:.number).keyboardType(.numberPad)
                }
            }
            Section("إشعارات الاكتمال") {
                Toggle("إشعار عند اكتمال الملف",isOn:$notify).onChange(of:notify) { _,on in
                    if on { Task { let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound])) ?? false; notify = ok } }
                }
                Toggle("صوت الإشعار",isOn:$sound)
            }
            Section("موارد التطبيق") {
                LabeledContent("RAM",value:sizeString(Int64(ram)))
                LabeledContent("CPU",value:String(format:"%.1f%%",cpu))
                LabeledContent("تنزيل الشبكة",value:sizeString(Int64(store.rates.values.reduce(0,+)))+"/s")
            }
        }.navigationTitle("الشبكة والإشعارات").onReceive(Timer.publish(every:1,on:.main,in:.common).autoconnect()) { now in
            let current = cpuTime(); cpu = max(0,(current-oldCPU)/max(0.001,now.timeIntervalSince(clock))*100)
            ram = memoryUse(); clock = now; oldCPU = current
        }
    }
}

struct ExportFile:UIViewControllerRepresentable {
    let url:URL
    func makeUIViewController(context:Context)->UIDocumentPickerViewController {
        UIDocumentPickerViewController(forExporting:[url],asCopy:true)
    }
    func updateUIViewController(_ controller:UIDocumentPickerViewController,context:Context) {}
}
