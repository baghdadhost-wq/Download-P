# PROGRESS

Record verified counts, current task, blockers and evidence. Initial status is unaudited; existing implementation may already satisfy tasks.

Checkpoint 1: 285 task cards extracted. Structural audit passed, T00-001 in progress. Base commit 4394e28 failed its release build in the FTP adapter. No feature acceptance is inferred from previous builds.

## Checkpoint 2 · repository audit
Reviewed every indexed objective at base 4394e28. The 285 per-task rows in task-state.json include source locations or missing-evidence notes. T00-001 VERIFIED; 79 IMPLEMENTED awaiting validation, 125 IN_PROGRESS with partial coverage and 80 NOT_STARTED. Passed original-tree comparison and four dependency-controller tests.

Checkpoint 3: T00-002 VERIFIED for deployment selection and availability documentation. T16-005 IN_PROGRESS; corrected the compiler errors, build pending. Six management/configuration tests passed. Device behavior remains unverified.

Checkpoint 4: T00-003 IMPLEMENTED; added core/client injection with dedicated package tests, preserving production session identity and storage layout. Swift test and Xcode build results to follow.
T00-003 advanced to TESTED after the 3/3 Swift package tests passed on Linux.

## مصفوفة الخصائص الأصلية عند تدقيق الأساس

حالة كل خاصية عند الجرد. يتتبع task-state.json تقدم المهام الهندسية التي قد تجمع عدة خصائص. كل ترقية لاحقة تحتاج دليلا خاصا بالخاصية.

| الخاصية | المهمة | حالة الخاصية | النطاق |
|---|---|---|---|
| R01.01 | T01-004 | IMPLEMENTED | تقسيم الملف إلى أجزاء وتحميلها بالتوازي. |
| R01.02 | T01-005 | IMPLEMENTED | دعم ما يصل إلى 32 اتصالا متزامنا لكل ملف. |
| R01.03 | T03-005 | IN_PROGRESS | إعادة تقسيم الأجزاء ديناميكيا أثناء التحميل. |
| R01.04 | T03-007 | IN_PROGRESS | إعادة توزيع الاتصالات عند اكتمال أحد الأجزاء. |
| R01.05 | T01-007 | IMPLEMENTED | إعادة استخدام الاتصالات المفتوحة مع الخادم. |
| R01.06 | T01-009 | IMPLEMENTED | دمج الأجزاء تلقائيا بعد اكتمالها. |
| R01.07 | T01-016 | IN_PROGRESS | الاستفادة القصوى من سرعة الإنترنت المتاحة. |
| R01.08 | T01-011 | IN_PROGRESS | دعم تنزيل الملفات كبيرة الحجم. |
| R01.09 | T01-012 | IN_PROGRESS | عرض سرعة التحميل اللحظية. |
| R01.10 | T01-012 | IN_PROGRESS | عرض متوسط سرعة التحميل. |
| R01.11 | T01-013 | IMPLEMENTED | عرض الوقت المتبقي وحجم البيانات المحملة. |
| R01.12 | T01-014 | IMPLEMENTED | تحميل عدة ملفات في وقت واحد. |
| R02.01 | T02-001 | IMPLEMENTED | إيقاف التحميل مؤقتا. |
| R02.02 | T02-001 | IMPLEMENTED | استئناف التحميل. |
| R02.03 | T02-005 | IMPLEMENTED | استعادة التحميل بعد انقطاع الإنترنت. |
| R02.04 | T02-010 | IN_PROGRESS | استعادة التنزيل بعد إعادة تشغيل الجهاز. |
| R02.05 | T02-007 | IN_PROGRESS | معالجة أخطاء الاتصال بالخادم. |
| R02.06 | T02-006 | IN_PROGRESS | إعادة محاولة الاتصال تلقائيا. |
| R02.07 | T02-002 | IMPLEMENTED | الاحتفاظ بالأجزاء المنزلة. |
| R02.08 | T02-004 | IN_PROGRESS | تحديث رابط التحميل عند انتهاء صلاحيته. |
| R02.09 | T02-003 | IN_PROGRESS | استئناف الملف دون إعادة تنزيله بالكامل إذا دعم الخادم ذلك. |
| R02.10 | T02-009 | IN_PROGRESS | حفظ حالة التنزيلات غير المكتملة. |
| R03.01 | T10-004 | IMPLEMENTED | التقاط روابط التحميل تلقائيا. |
| R03.02 | T10-005 | IN_PROGRESS | إضافة زر التنزيل بواسطة برنامج التحميل الخاص. |
| R03.03 | T10-005 | IN_PROGRESS | مراقبة عمليات التنزيل. |
| R03.04 | T10-008 | IMPLEMENTED | مراقبة الروابط المنسوخة إلى الحافظة ضمن صلاحيات النظام. |
| R03.05 | T10-009 | IMPLEMENTED | التقاط التنزيلات من التطبيقات الأخرى. |
| R03.06 | T10-001 | NOT_STARTED | إضافة متصفحات مخصصة. |
| R03.07 | T10-012 | IN_PROGRESS | تحديد امتدادات الالتقاط التلقائي. |
| R03.08 | T10-012 | IN_PROGRESS | استثناء مواقع وروابط معينة. |
| R03.09 | T10-013 | IN_PROGRESS | اختصارات لوحة مفاتيح لفرض التحميل أو منعه. |
| R03.10 | T10-014 | IN_PROGRESS | استخدام جلسة المتصفح عند تنزيل الملفات التي تتطلب تسجيل الدخول. |
| R04.01 | T12-001 | IMPLEMENTED | اكتشاف الفيديو أثناء تشغيله. |
| R04.02 | T12-001 | IMPLEMENTED | إظهار زر تنزيل عائم فوق الفيديو. |
| R04.03 | T12-002 | IN_PROGRESS | اختيار الجودة والدقة المتوفرة. |
| R04.04 | T12-002 | IN_PROGRESS | اختيار صيغة الفيديو المتاحة. |
| R04.05 | T12-003 | IMPLEMENTED | اكتشاف الملفات الصوتية. |
| R04.06 | T12-004 | IN_PROGRESS | دعم أنواع البث المجزأ. |
| R04.07 | T12-007 | IMPLEMENTED | تحميل عدة مقاطع بالتزامن. |
| R04.08 | T04-014 | IN_PROGRESS | استمرار التحميل في الخلفية بعد مغادرة المشاهدة ضمن قيود النظام. |
| R04.09 | T12-008 | IMPLEMENTED | تجميع أجزاء الوسائط المدعومة. |
| R04.10 | T12-013 | IN_PROGRESS | التعامل مع الوسائط غير المحمية بنظام DRM. |
| R05.01 | T13-001 | IMPLEMENTED | تحديد وقت بدء التنزيل. |
| R05.02 | T13-001 | IMPLEMENTED | تحديد وقت إيقاف التنزيل. |
| R05.03 | T13-001 | IMPLEMENTED | جدولة التحميل حسب أيام الأسبوع. |
| R05.04 | T13-001 | IMPLEMENTED | إنشاء جداول زمنية متعددة. |
| R05.05 | T13-002 | IMPLEMENTED | جدولة التحميل المتكرر. |
| R05.06 | T05-005 | IMPLEMENTED | تحديد عدد الملفات التي تنزل بالتزامن. |
| R05.07 | T13-007 | BLOCKED | إغلاق الجهاز بعد اكتمال المهام إذا سمح نظام التشغيل. |
| R05.08 | T13-007 | BLOCKED | قطع اتصال الإنترنت بعد الانتهاء إذا سمح النظام. |
| R05.09 | T13-003 | IMPLEMENTED | مزامنة الملفات دوريا عند تحديثها على الخادم. |
| R05.10 | T13-002 | IMPLEMENTED | تشغيل قوائم التحميل تلقائيا في أوقات محددة. |
| R06.01 | T05-001 | IN_PROGRESS | إنشاء طوابير متعددة. |
| R06.02 | T05-001 | IN_PROGRESS | تسمية كل طابور بصورة مستقلة. |
| R06.03 | T05-002 | IMPLEMENTED | نقل الملفات بين الطوابير. |
| R06.04 | T05-003 | IN_PROGRESS | تغيير ترتيب وأولوية الملفات. |
| R06.05 | T05-004 | IMPLEMENTED | بدء طابور كامل أو إيقافه. |
| R06.06 | T05-005 | IMPLEMENTED | تحديد عدد التنزيلات المتزامنة لكل طابور. |
| R06.07 | T05-007 | IN_PROGRESS | الفصل بين طوابير التنزيل والمزامنة. |
| R06.08 | T13-001 | IMPLEMENTED | إضافة ملفات للتنزيل لاحقا. |
| R07.01 | T06-001 | IN_PROGRESS | تحديد الحد الأقصى لسرعة التنزيل. |
| R07.02 | T06-002 | IN_PROGRESS | منع استهلاك كامل سرعة الإنترنت. |
| R07.03 | T06-004 | IN_PROGRESS | تحديد حصة بيانات خلال مدة معينة. |
| R07.04 | T06-002 | IN_PROGRESS | تفعيل حدود السرعة وإلغاؤها. |
| R07.05 | T01-005 | IMPLEMENTED | تعديل عدد الاتصالات بالخادم. |
| R07.06 | T06-006 | IMPLEMENTED | ضبط نوع اتصال الإنترنت. |
| R08.01 | T14-001 | IMPLEMENTED | اكتشاف الروابط الداخلية للمواقع. |
| R08.02 | T14-002 | IN_PROGRESS | استخراج الصور. |
| R08.03 | T14-002 | IN_PROGRESS | استخراج الفيديو. |
| R08.04 | T14-002 | IN_PROGRESS | استخراج الصوت. |
| R08.05 | T14-002 | IN_PROGRESS | استخراج PDF والمستندات. |
| R08.06 | T14-002 | IN_PROGRESS | تنزيل صفحات HTML. |
| R08.07 | T14-006 | IN_PROGRESS | تنزيل المواقع المدعومة لتصفحها دون إنترنت. |
| R08.08 | T14-004 | IN_PROGRESS | تحديد عمق البحث داخل الموقع. |
| R08.09 | T14-004 | IN_PROGRESS | تحديد امتدادات الملفات المطلوبة. |
| R08.10 | T14-004 | IN_PROGRESS | استثناء ملفات أو مسارات معينة. |
| R08.11 | T14-007 | IN_PROGRESS | حفظ المشاريع وإعادة تشغيلها. |
| R08.12 | T14-008 | IN_PROGRESS | جدولة فحص الموقع وتنزيل تحديثاته. |
| R09.01 | T15-001 | IMPLEMENTED | إدخال مجموعة روابط دفعة واحدة. |
| R09.02 | T15-001 | IMPLEMENTED | استيراد الروابط من الحافظة. |
| R09.03 | T15-003 | IN_PROGRESS | استخراج روابط التنزيل من صفحة. |
| R09.04 | T15-005 | IN_PROGRESS | تحديد عدة روابط وتنزيلها معا. |
| R09.05 | T15-004 | IN_PROGRESS | توليد روابط متسلسلة بنمط رقمي. |
| R09.06 | T15-002 | IN_PROGRESS | استيراد قوائم التنزيل وتصديرها. |
| R10.01 | T07-001 | IMPLEMENTED | Categories — تصنيف الملفات تلقائيا. |
| R10.02 | T07-001 | IMPLEMENTED | Custom Categories — إنشاء تصنيفات خاصة. |
| R10.03 | T07-002 | IN_PROGRESS | Save Path — تحديد مسار الحفظ. |
| R10.04 | T07-002 | NOT_STARTED | Temporary Directory — تحديد مسار الملفات المؤقتة. |
| R10.05 | T07-008 | IN_PROGRESS | File Properties — عرض خصائص الملف. |
| R10.06 | T07-006 | IN_PROGRESS | Rename — تغيير اسم الملف. |
| R10.07 | T07-008 | IN_PROGRESS | Search — البحث في التنزيلات. |
| R10.08 | T07-008 | IN_PROGRESS | Sorting — ترتيب الملفات. |
| R10.09 | T07-011 | IMPLEMENTED | ZIP Preview — معاينة محتويات بعض الملفات المضغوطة قبل تنزيلها. |
| R10.10 | T07-009 | IMPLEMENTED | Download History — الاحتفاظ بسجل التنزيلات. |
| R10.11 | T07-007 | IN_PROGRESS | Drag & Drop — السحب والإفلات. |
| R10.12 | T07-003 | IN_PROGRESS | Open Folder — فتح مجلد الملف. |
| R11.01 | T16-002 | IN_PROGRESS | HTTP لتنزيل الملفات. |
| R11.02 | T16-002 | IN_PROGRESS | HTTPS لتنزيل الملفات باتصال مشفر. |
| R11.03 | T16-005 | IN_PROGRESS | FTP لنقل الملفات. |
| R11.04 | T16-009 | NOT_STARTED | MMS لبث الوسائط. |
| R11.05 | T01-002 | IMPLEMENTED | HTTP Range Requests للتحميل المجزأ. |
| R11.06 | T16-004 | IN_PROGRESS | Proxy للاتصال عبر خادم وسيط. |
| R11.07 | T16-004 | IN_PROGRESS | SOCKS Proxy للاتصال عبر خادم وسيط. |
| R11.08 | T08-003 | IMPLEMENTED | Basic Authentication للمصادقة الأساسية. |
| R11.09 | T08-004 | IN_PROGRESS | NTLM للمصادقة. |
| R11.10 | T08-004 | IN_PROGRESS | Kerberos للمصادقة. |
| R11.11 | T08-004 | IN_PROGRESS | Negotiate للتفاوض على آلية المصادقة. |
| R12.01 | T08-001 | IMPLEMENTED | حفظ بيانات الدخول للمواقع بأمان. |
| R12.02 | T08-003 | IMPLEMENTED | المصادقة باسم المستخدم وكلمة المرور. |
| R12.03 | T08-006 | IN_PROGRESS | تخصيص User-Agent. |
| R12.04 | T10-014 | IN_PROGRESS | الاستفادة من جلسات المتصفح المدعومة. |
| R12.05 | T08-009 | NOT_STARTED | إعداد بيانات مصادقة خوادم البروكسي. |
| R12.06 | T02-004 | IN_PROGRESS | تحديث عنوان التنزيل المنتهي الصلاحية. |
| R12.07 | T08-007 | IN_PROGRESS | التعامل مع Cookies. |
| R12.08 | T17-002 | IMPLEMENTED | التعامل مع روابط تتطلب تسجيل الدخول. |
| R13.01 | T09-006 | NOT_STARTED | التكامل مع برامج مكافحة الفيروسات الخارجية حيث يدعم النظام. |
| R13.02 | T09-006 | NOT_STARTED | فحص الملفات تلقائيا بعد اكتمال التنزيل. |
| R13.03 | T09-001 | IN_PROGRESS | دعم الاتصالات المشفرة HTTPS. |
| R13.04 | T09-006 | NOT_STARTED | تحديد معاملات تشغيل برنامج مكافحة الفيروسات. |
| R13.05 | T02-005 | IMPLEMENTED | حماية تقدم التنزيل من الضياع نتيجة انقطاع الاتصال. |
| R13.06 | T08-001 | IMPLEMENTED | حماية بيانات المصادقة وتسجيل الدخول. |
| R14.01 | T11-008 | IMPLEMENTED | الوضع الليلي والنهاري. |
| R14.02 | T11-009 | IN_PROGRESS | دعم اللغة العربية. |
| R14.03 | T11-009 | IN_PROGRESS | دعم لغات متعددة. |
| R14.04 | T11-014 | NOT_STARTED | تخصيص شريط الأدوات. |
| R14.05 | T11-014 | IN_PROGRESS | تغيير الأيقونات والثيمات. |
| R14.06 | T11-014 | NOT_STARTED | إظهار أعمدة المعلومات وإخفاؤها. |
| R14.07 | T11-015 | IMPLEMENTED | تخصيص الإشعارات. |
| R14.08 | T11-015 | IMPLEMENTED | تخصيص الأصوات. |
| R14.09 | T11-003 | IN_PROGRESS | عرض شريط تقدم التحميل. |
| R14.10 | T11-003 | IN_PROGRESS | عرض تفاصيل الاتصالات المنفردة. |
| R14.11 | T11-004 | IN_PROGRESS | عرض حجم الملف وسرعة تنزيله ونسبة الإنجاز. |
| R14.12 | T11-004 | IN_PROGRESS | عرض حالة دعم استئناف التنزيل. |
| R14.13 | T11-016 | BLOCKED | تصغير البرنامج إلى منطقة إشعارات النظام إذا كانت متوفرة. |
| R15.01 | T18-006 | BLOCKED | التشغيل التلقائي عند بدء نظام التشغيل إذا كان مدعوما. |
| R15.02 | T18-006 | IN_PROGRESS | استقبال أوامر التحميل من سطر الأوامر CLI. |
| R15.03 | T18-001 | IMPLEMENTED | تشغيل التنزيلات بواسطة Scripts. |
| R15.04 | T18-004 | IMPLEMENTED | استقبال روابط من البرامج الخارجية. |
| R15.05 | T10-009 | IMPLEMENTED | التكامل مع قوائم المتصفح. |
| R15.06 | T10-008 | IMPLEMENTED | مراقبة الحافظة. |
| R15.07 | T18-006 | IN_PROGRESS | التحقق من تحديثات البرنامج. |
| R16.01 | T01-001 | IN_PROGRESS | تحليل حجم الملف قبل البدء. |
| R16.02 | T01-004 | IMPLEMENTED | تقسيم الملف إلى نطاقات متعددة. |
| R16.03 | T03-003 | IN_PROGRESS | مراقبة سرعة كل اتصال بصورة مستقلة. |
| R16.04 | T03-004 | NOT_STARTED | اكتشاف الاتصالات البطيئة. |
| R16.05 | T03-005 | IN_PROGRESS | إعادة توزيع الأجزاء المتبقية. |
| R16.06 | T03-007 | IN_PROGRESS | إعادة استخدام الاتصالات التي أنهت مهامها. |
| R16.07 | T03-007 | IN_PROGRESS | تقليل الانتظار بين الاتصالات. |
| R16.08 | T01-009 | IMPLEMENTED | دمج الأجزاء بالترتيب الصحيح. |
| R16.09 | T03-009 | IN_PROGRESS | ضمان عدم تكرار البيانات أو فقدانها. |
| R17.01 | T20-002 | IN_PROGRESS | BitTorrent — تحميل ملفات التورنت. |
| R17.02 | T20-002 | IN_PROGRESS | Magnet Links — دعم روابط Magnet. |
| R17.03 | T19-001 | NOT_STARTED | REST API — التحكم البرمجي بالتحميل. |
| R17.04 | T20-006 | IMPLEMENTED | Web Dashboard — لوحة تحكم عبر المتصفح. |
| R17.05 | T20-009 | IN_PROGRESS | Remote Download — إدارة التنزيل عن بعد. |
| R17.06 | T20-010 | IN_PROGRESS | Distributed Download — تنزيل موزع بين أجهزة متعددة. |
| R17.07 | T20-014 | NOT_STARTED | AI Integration — إدارة التنزيلات بالذكاء الاصطناعي. |
| R17.08 | T16-007 | IMPLEMENTED | SFTP — نقل الملفات بأمان. |
| R17.09 | T16-008 | IMPLEMENTED | WebDAV — الاتصال بخوادم الملفات. |
| R17.10 | T20-017 | IMPLEMENTED | Cross Platform — دعم أنظمة تشغيل مختلفة. |
| R18.01 | T01-004 | IMPLEMENTED | إنشاء محرك متعدد الاتصالات باستخدام Swift. |
| R18.02 | T03-005 | IN_PROGRESS | دعم التقسيم الديناميكي للملفات. |
| R18.03 | T04-007 | IN_PROGRESS | دعم التنزيل في الخلفية ضمن قيود iPadOS. |
| R18.04 | T10-006 | IMPLEMENTED | إنشاء متصفح داخلي مع اكتشاف روابط الوسائط. |
| R18.05 | T12-005 | IMPLEMENTED | دعم HLS وDASH غير المحميين. |
| R18.06 | T12-008 | IMPLEMENTED | دمج الصوت والفيديو. |
| R18.07 | T17-003 | IN_PROGRESS | دعم تنزيل نماذج الذكاء الاصطناعي من Hugging Face. |
| R18.08 | T17-004 | IN_PROGRESS | تنزيل مستودعات النماذج بجميع الملفات المطلوبة. |
| R18.09 | T01-010 | IMPLEMENTED | التحقق من سلامة الملفات باستخدام SHA-256. |
| R18.10 | T19-002 | IMPLEMENTED | دعم REST API للتحكم عن بعد. |
| R18.11 | T20-006 | IMPLEMENTED | إنشاء لوحة تحكم عبر المتصفح. |
| R18.12 | T20-007 | IN_PROGRESS | مراقبة استهلاك الرام والمعالج والشبكة. |
| R18.13 | T16-008 | IMPLEMENTED | دعم WebDAV وSFTP. |
| R18.14 | T07-003 | IMPLEMENTED | التكامل مع تطبيق Files. |
| R18.15 | T11-001 | IMPLEMENTED | تخصيص الواجهة تلقائيا لأبعاد شاشة iPad. |
| R18.16 | T11-011 | IMPLEMENTED | دعم الوضع الأفقي والعمودي. |
| R18.17 | T11-012 | IMPLEMENTED | دعم تعدد النوافذ. |
| R18.18 | T20-012 | IN_PROGRESS | استخدام الذكاء الاصطناعي لتصنيف الملفات وإدارة مهام التنزيل. |
| R18.19 | T04-007 | IN_PROGRESS | أولوية المستخدم: استمرار التنزيل عند الخروج من التطبيق والانتقال إلى تطبيق آخر. |

Checkpoint 6: T22-001 VERIFIED using actual loopback HTTP responses. Native simulator delivery remains open; the fixture alone cannot establish background transfer behavior.

T22-002 VERIFIED: the shared fixture now serves deterministic redirect, malformed range and validator-change paths. Four fixture tests passed. Transfer-engine rejection handling remains a separate app test.

T22-003 VERIFIED. Eleven Python tests passed. The network fixture distinguishes connection truncation, stalled responses and slow peers.

T22-004 TESTED at planner level. The shipping merge path now checks exact interval coverage before publishing, even when no reference digest is supplied. Six Swift tests passed; live delegate cancellation is outstanding.

T16-005 remains IN_PROGRESS pending native FTP verification. Local fixture transfer/failure checks and six portable Swift cases passed.

T23-005 IN_PROGRESS: added continuous validation of the 285-card graph, baseline inventory and Python regression suite. iOS build and simulator remain independently tracked.

T00-006 TESTED: queued, paused, resumed, failed and completed events now use a structured redacted diagnostic type. Two secret-redaction tests passed within the eight-test Swift suite.

T00-003 VERIFIED following successful native integration run 46198673734. This run passed the simulator transfer test; older run 46198510967 timed out during segmented transfer.

T00-004 VERIFIED. The scheduler, pause, retry, failure and merge paths use the same portable state machine. All 25 state pairs and the persisted representation were exercised.

T00-005 VERIFIED. Versioned manifest snapshots retain the prior readable generation. Damaged or unsupported snapshots cannot be silently replaced by an empty download list. Thirteen Swift cases passed.

T03-011 TESTED. Reproduced a historical CI timeout after a partial wave of ranges. New default submits an entire fixed batch after probing. Adaptive allocation remains selectable and is used for byte budgets. Fourteen Swift tests passed.
