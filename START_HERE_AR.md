# طريقة الاستخدام

فك الضغط. ارفع محتويات المجلد إلى جذر المستودع على فرع مخصص. إذا وجدت ملفات بنفس الأسماء، ادمج محتواها ولا تستبدل سجل التقدم السابق. هذه الحزمة لا تتضمن كود التطبيق.

أرسل إلى وكيل البرمجة: اقرأ AGENTS.md وMASTER_REQUIREMENTS.md وTASK_INDEX.md وPROGRESS.md وHANDOFF.md، افحص الكود الموجود ثم نفذ أول مهمة مؤهلة، واختبرها واحفظ التقدم وانتقل للتالية حتى نفاد الحدود.

الأوامر (Python 3):

```sh
python3 scripts/taskctl.py next
python3 scripts/taskctl.py progress
python3 scripts/taskctl.py audit
python3 scripts/taskctl.py set T00-001 IN_PROGRESS
python3 scripts/taskctl.py set T00-001 VERIFIED --evidence 'commit and test result'
```

الترتيب إرشادي وليس سلسلة اعتماديات إجبارية. على الوكيل التحقق من الاعتماديات الفعلية. لا يتم تشغيل الوكيل تلقائيا بمجرد رفع الملفات.
