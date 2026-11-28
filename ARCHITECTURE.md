# ARCHITECTURE

Document existing architecture, module boundaries, state machine, persistence and background ownership. Do not replace sound existing architecture.


# بنية التطبيق

يولد XcodeGen مشروع DownloadP من project.yml. يعمل التطبيق على iPhone وiPad من iOS 17. التطبيق والملحق هدفان منفصلان. الحزمة في Package.swift تتيح لتطبيقات أخرى استدعاء واجهاته.

| المكون | مسؤوليته وحدود التشغيل |
|---|---|
| App/DownloadP.swift | مشاهد SwiftUI، الروابط الخارجية، الملفات والطوابير، دورة الحياة وتسليم أحداث URLSession الخلفية. |
| App/Transfers.swift | حالة الأعمال والأجزاء في Application Support/Transfers/jobs.json، وجدولة URLSessionDownloadTask باستخدام معرف جلسة ثابت. ملفات الأجزاء بأسماء UUID. يستعيد المهام الموجودة من النظام بواسطة taskDescription. |
| App/Policies.swift وApp/Sync.swift | النوافذ الأسبوعية وحصة طلبات النطاق والسرعة، وفحص HEAD للمزامنة والتصنيف الدلالي على الجهاز. تشغيل الفحوص يتطلب وقت تنفيذ يمنحه النظام. |
| App/Browser.swift | WKWebView، استخراج روابط العناصر والموارد، عمليات التنزيل التي يطلقها المستخدم وملفات تعريف الارتباط. لا يستطيع قراءة جلسة Safari العامة. |
| App/OfflineVideo.swift وApp/Dash.swift | AVAssetDownloadURLSession لحزم HLS. تحليل DASH الثابت، تنزيل المسارات بمحرك HTTP، ثم تصدير MP4 عبر AVFoundation. لا يوجد مسار لفك DRM. |
| App/SiteArchive.swift | زحف محدود للمضيف نفسه، تحليل SwiftSoup وإعادة كتابة الروابط وحفظ نسخة محلية في Documents/Sites. |
| App/RemoteFiles.swift وApp/ExtraSources.swift | WebDAV وSFTP وFTP والتحكم في Transmission. لكل منها مسار تشغيل مختلف عن جلسة HTTP الخلفية. |
| App/Automation.swift | إجراءات Shortcuts، Keychain، خادم Network.framework، توثيق Bearer، HTTP على الجهاز وTLS اختياري للشبكة المحلية. |
| App/Inspection.swift | قراءة فهرس ZIP بطلبات نطاق، إعدادات الشبكة، تصدير الملفات وقياسات موارد التطبيق. |
| Share/ وShared/ | ملحق المشاركة يسجل مدخلات Inbox ذرية في App Group. يستورد التطبيق الروابط باستخدام مفتاح ثابت عند تنشيطه. |
| Integration/DownloadPClient.swift وTools/downloadp.py | تسليم روابط لتطبيق iPad وتحكم برمجي من أجهزة أخرى. توزيع CLI يسند ملفات كاملة للأجهزة. |
| Tests/background.py و.github/workflows/ios.yml | بناء جهاز ومحاكي، تغليف IPA غير موقع، خادم ملفات اختبار والتحقق من نطاقات النقل وتطابق الناتج. |

## دورة حياة الملف

1. تحفظ قائمة المهام ثم يعاد ربط جلسة النظام. يختبر طلب صغير دعم النطاق والهوية. يُستخدم طلب كامل عند غياب شروط التقسيم الآمن.
2. يخصص المحرك نطاقات من مساحة غير مسندة. تحتوي الطلبات الجزئية على If-Range. يقارن الاستجابة بطول الجزء وContent-Range وهوية النسخة. الإيقاف يحتفظ بالقطع المكتملة، ويستفيد الطلب الكامل من resume data عندما توفرها Foundation.
3. ينقل مفوض التنزيل الملف المؤقت قبل عودته. بعد اكتمال جميع النطاقات، تجمع الأجزاء مرتبة في ملف مؤقت ويحسب SHA-256 تدريجيا. ينشر الملف في Documents ثم تحفظ الحالة قبل تنظيف الأجزاء.
4. عند فتح التطبيق يفحص الأجزاء المحفوظة ويعيد بناء العمل الناقص. يتطلب إثبات التعافي بعد الانقطاع وإعادة التشغيل اختبارات منفصلة.

## حدود دورة الحياة

نقل HTTP وHLS موكل للنظام. يستمر النقل المؤهل عند تعليق التطبيق، بينما يمكن للإغلاق القسري أن يلغي مهامه. خادم REST والزحف ومراقبة الموارد وتصدير DASH تحتاج وقت معالجة داخل التطبيق. فتح نافذة ثانية، أو ظهور الإشعار، أو نجاح Xcode لا يبرهن على وصول بيانات أثناء التعليق. تمر مواعيد الخلفية عبر earliestBeginDate ويحدد النظام موعد التنفيذ الفعلي.

[دليل Apple للتنزيلات الخلفية](https://developer.apple.com/documentation/foundation/downloading-files-in-the-background) · [أسباب إلغاء المهمة الخلفية](https://developer.apple.com/documentation/foundation/url-session-background-task-cancellation-reasons)

T00-003 introduces DownloadPCore for the transfer storage layout. The iOS target imports that local package. The production Transfers initializer retains the same two system directories and background session identifier; its designated initializer accepts directories, a FileManager and a session-configuration factory. The reusable REST client accepts a URLSession with .shared as its default. PackageTests exercises these seams.
