import Foundation
import SwiftUI

struct QueueWindow:Codable,Identifiable {
    var id = UUID()
    var queue:String
    var weekdays:[Int]
    var start:Int
    var end:Int
    func contains(_ date:Date, calendar:Calendar = .current)->Bool {
        let now = calendar.component(.hour,from:date)*60+calendar.component(.minute,from:date)
        let day = calendar.component(.weekday,from:date)
        if start < end { return weekdays.contains(day) && now >= start && now < end }
        let yesterday = day == 1 ? 7 : day-1
        return (weekdays.contains(day) && now >= start) || (weekdays.contains(yesterday) && now < end)
    }
}
enum Rules {
    static var windows:[QueueWindow] {
        get { UserDefaults.standard.data(forKey:"windows").flatMap { try? JSONDecoder().decode([QueueWindow].self,from:$0) } ?? [] }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue),forKey:"windows") }
    }
    static func open(_ queue:String,at date:Date)->Bool {
        let windows = Self.windows.filter{$0.queue == queue}
        return windows.isEmpty || windows.contains{$0.contains(date)}
    }
    static func nextOpening(_ queue:String,after date:Date)->Date {
        let windows = Self.windows.filter{$0.queue == queue}
        guard !windows.isEmpty,!windows.contains(where:{$0.contains(date)}) else { return date }
        let calendar = Calendar.current
        return windows.flatMap { w in w.weekdays.compactMap { day in
            calendar.nextDate(after:date,matching:DateComponents(hour:w.start/60,minute:w.start%60,weekday:day),matchingPolicy:.nextTime)
        } }.min() ?? date
    }
}
struct PolicyScreen:View {
    @State private var windows = Rules.windows
    @State private var queue = "Main"
    @State private var days = Set(1...7)
    @State private var start = Date()
    @State private var end = Date().addingTimeInterval(3600)
    @AppStorage("rateKiB") var rate = 0
    @AppStorage("quotaMiB") var quota = 0
    var body:some View {
        Form {
            Section("طلبات النطاقات الجديدة") {
                LabeledContent("هدف السرعة KiB/s") { TextField("0",value:$rate,format:.number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                LabeledContent("حصة الأجزاء في اليوم MiB") { TextField("0",value:$quota,format:.number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                Text("الصفر يلغي الحد. يوزع المحرك مواعيد بدء الأجزاء، وقد ترتفع السرعة اللحظية عند وصول جزء. الملفات ذات الطلب الواحد خارج هذه الحدود.").font(.caption)
            }
            Section("نافذة تشغيل أسبوعية") {
                TextField("الطابور",text:$queue)
                ForEach(1...7,id:\.self) { d in
                    Toggle(Calendar.current.weekdaySymbols[d-1],isOn:Binding(get:{days.contains(d)},set:{if $0 { days.insert(d) } else { days.remove(d) }}))
                }
                DatePicker("بداية النافذة",selection:$start,displayedComponents:.hourAndMinute)
                DatePicker("نهاية النافذة",selection:$end,displayedComponents:.hourAndMinute)
                Button("حفظ الجدول") {
                    func minutes(_ d:Date)->Int { Calendar.current.component(.hour,from:d)*60+Calendar.current.component(.minute,from:d) }
                    windows.append(QueueWindow(queue:queue,weekdays:days.sorted(),start:minutes(start),end:minutes(end)))
                    Rules.windows = windows; Transfers.shared.applyWindows()
                }.disabled(days.isEmpty || queue.isEmpty)
            }
            ForEach(windows) { w in
                HStack { Text(w.queue+" · "+String(format:"%02d:%02d – %02d:%02d",w.start/60,w.start%60,w.end/60,w.end%60)); Spacer()
                    Button(role:.destructive) { windows.removeAll{$0.id == w.id}; Rules.windows = windows; Transfers.shared.applyWindows() } label:{ Image(systemName:"trash") }
                }
            }
        }.navigationTitle("الجدولة والحدود")
    }
}
