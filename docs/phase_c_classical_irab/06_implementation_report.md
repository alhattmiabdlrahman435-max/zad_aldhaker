# تقرير التنفيذ البرمجي — السيناريو C (كتب الإعراب التراثية)
**المشروع:** زاد الذاكر (`E:\zad_aldhaker`) — الفرع: `phase1-ui-redesign`  
**تاريخ الإنجاز:** 2026-12-17  
**القرار المنفَّذ:** `PARTIAL IMPLEMENTATION — SCENARIO C`

---

## 1. ملخص التعديلات البرمجية

| الملف | الحالة | عدد الأسطر | الوصف الهندسي |
|---|---|---|---|
| `lib/quran/services/quran_syntax_tree_store.dart` | معدَّل | 190 | فهرسة `_wordPositionsByAyah` وإضافة معامل اختياري `includeMorphologyEnrichment = true` في `getAyahSyntaxNodes()` مع fallback `_fallbackWordTextFromEdges()` لفصل الاقتران الحتمي عن `QuranLinguisticStore` دون تغيير أي عقدة أو علاقة أو `headWordPos`. |
| `lib/quran/models/quran_tafsir_catalog.dart` | معدَّل | 474 | إعادة استخدام العكبري (`quranpedia-e3rab-309`) والسمين الحلبي (`al-dur-al-masun-lil-samin-al-halabi`) وإضافة أبو جعفر النحاس (`quranpedia-e3rab-318`)؛ تصحيح `expectedAyahCount` للكتب ذات التجميع (`1545` للعكبري، `1350` للنحاس) لتتطابق مع البنية الفعلية لحزم `meibassam/Quran-Data-JSON`. |
| `lib/quran/services/quran_tafsir_manager_service.dart` | معدَّل | 460 | قراءة `expectedAyahCount` من الفهرس المحدَّث `kDefaultTafsirCatalog` أثناء التحقق من سلامة الحزمة (`verifyPackMapIntegrity`) لضمان عدم تأثر المستخدمين ببيانات SQLite السابقة عند تحديث الفهرس. |
| `lib/quran/widgets/scholarly/classical_irab_books_section.dart` | جديد | 339 | واجهة «كتب الإعراب التراثية» ببطاقات قابلة للطي افتراضياً، تنزيل اختياري عند الطلب مع شريط تقدم وإلغاء وإعادة محاولة، حفظ محلي مضغوط للعمل دون إنترنت، بحث داخل النص الطويل (> 600 حرف)، تنسيق عرضي عبر `TafsirTextFormatter`، وإشعار واضح عند غياب نص مستقل للآية. |
| `lib/quran/widgets/scholarly/ayah_irab_tab.dart` | معدَّل | 183 | إضافة الوضع الثالث الاختياري **«كتب الإعراب التراثية»** (`_viewMode == 2`) مع الإبقاء التام على الوضعين الحاليين: «شجرة الإعراب التفاعلية» (`0`) و«إعراب الكلمات التفصيلي» (`1`). |
| `lib/quran/widgets/sheets/mushaf_sources_licenses_sheet.dart` | جديد | 222 | شاشة **«المصادر العلمية والتراخيص»** الكاملة بواجهة RTL توثّق الجهات والمؤلفين وتفصل صراحةً بين ترخيص الكود وترخيص البيانات وشروط الإسناد والتحويلات مع إمكانية نسخ الرابط. |
| `lib/quran/widgets/sheets/mushaf_settings_sheet.dart` | معدَّل | 289 | إضافة مدخل مباشر لفتح «المصادر العلمية والتراخيص» داخل إعدادات المصحف. |
| `lib/quran/widgets/navigation/mushaf_tools_sidebar.dart` | معدَّل | 219 | إضافة مدخل «المصادر العلمية والتراخيص» ضمن قسم «أدوات إضافية» في الشريط الجانبي. |
| `test/quran_phase_c_classical_irab_test.dart` | جديد | 254 | اختبارات وحدة وواجهة وعدم تراجع شاملة للسيناريو C (فصل الاقتران، الفهرس، بطاقات الكتب، النص المفقود، وشاشة المصادر والتراخيص). |
| `test/quran_phase3_features_test.dart` | معدَّل | 425 | تحديث توقع عدد حزم الفهرس (`24 -> 25`) وحد `expectedAyahCount` ليشمل الكتب التراثية المجمَّعة (`>= 1000`). |

---

## 2. القيود التي تم الالتزام بها حرفياً
- لم يُستبدل QAC أو EQTB ولم يُستخدم MASAQ.
- لم تُضمَّن نصوص كتب الإعراب داخل `assets/` في حزمة APK؛ جميعها تُنزَّل اختيارياً عند الطلب وتُخزَّن مضغوطة محلياً في `app_flutter/quran_packs/`.
- لم يُمس نظام تتبع التلاوة الصوتي أو Firebase أو أي ميزة خارج نطاق السيناريو C.
- جميع ملفات `lib/quran/` تحت حد 500 سطر مع `0` استخدام لـ `part` أو `part of`.
