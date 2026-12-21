# Application Compatibility Analysis — تحليل توافق المصادر البديلة مع بنية التطبيق

**المشروع:** زاد الذاكر (`E:\zad_aldhaker`)  
**تاريخ التحليل:** 2026-12-17  
**النماذج المعتمدة في التطبيق (دون تغيير واجهات المستخدم):**
- `WordLinguisticAnalysis` + `WordMorphSegment` + `RootOccurrence` ([`quran_linguistic_models.dart`](file:///E:/zad_aldhaker/lib/quran/models/quran_linguistic_models.dart))
- `WordSyntaxEdge` + `AyahSyntaxTreeNode` ([`quran_syntax_tree_models.dart`](file:///E:/zad_aldhaker/lib/quran/models/quran_syntax_tree_models.dart))

**الخدمات والواجهات المستهدفة:**
`QuranLinguisticStore`, `QuranLinguisticParser`, `QuranSyntaxTreeStore`, `WordMorphologySection`, `WordIrabSection`, `AyahSyntaxTreeView`, `RootOccurrencesSheet`, `UnifiedWordCardSheet`.

---

## 1. تحليل التوافق التفصيلي لكل مصدر بديل

| سؤال التوافق المعماري | **MAQAM** (للصرف) | **MASAQ** (للصرف والنحو معاً) | **QuranMorph** (للصرف فقط) | **كتب الإعراب التراثية** (للنحو النصي) |
|---|---|---|---|---|
| **1. هل يمكن تحويله إلى النموذج الحالي دون تغيير UI؟** | **نعم بالكامل** (`WordLinguisticAnalysis`) مع تحويل جميع الـ 22 سمة إلى عربية مقروءة | **نعم للصرف**؛ و**شرطياً للنحو** إذا تأكد وجود عمود `headWordPos` الرقمي في ملف Mendeley | **جزئياً فقط** (يملأ `lemma` و`posAr` فقط ويترك باقي الحقول فارغة) | **لا** بالنسبة لـ `AyahSyntaxTreeView`؛ **نعم** بالنسبة لبطاقة الإعراب النصية في `DynamicTafsirPacksSection` |
| **2. هل يحتاج إلى Parser جديد؟** | **نعم** (`MaqamLinguisticParser` أو استبدال `QuranLinguisticParser` بوسوم CAMeL: `noun`, `verb`, `prc0..3`, `enc0..1`, `cas: n/a/g/u`, `asp`, `mod`, `vox`) | **نعم** (محلل لأعمدة MASAQ الـ 20) | **نعم** (محلل لوسوم SAMA/Qabas الـ 40) | **لا** (يعمل بالفعل عبر `QuranTafsirManagerService`) |
| **3. هل يحتاج إلى Mapping بين معرفات الكلمات؟** | **لا!!** تم التحقق محلياً (`2026-12-17`): **`77,429 / 77,429`** إحداثي (`surah:ayah:word_index`) مطابق **بنسبة 100% (`DIFF = 0`)** لخط الأساس الحالي! | **محتمل** (يلزم فحص تقسيم الكلمات في ملف Mendeley مقابل `qcf_quran_lite`) | **محتمل طفيف** (بسبب فارق آية واحدة: `6,235` مقابل `6,236`) | **لا** (مستوى `surah:ayah` فقط) |
| **4. هل سيفقد بعض الحقول مقارنة بالحالي؟** | **لا يفقد أي حقل جوهري** بل **يضيف** (`+78` جذراً، `100%` لمّة، معنى إنجليزي `stemgloss`، العاقل/غير العاقل `rat`، والرسمين العثماني والإملائي). الحقل الوحيد غير الصريح هو وزن الفعل العربي (`VF` مثل `أفعل`/`استفعل`) الذي يمكن استنتاجه أو استغناؤه. | `Unknown` بدقة حتى فحص ملف Mendeley (خاصةً العوامل المقدّرة `(*)` وعدد الأدوار `72` مقابل `115`) | **نعم — يفقد حقولاً جوهرية:** الجذر المباشر، التحليل المقطعي، الضمائر المتصلة، الحالة الإعرابية، وتصريف الأفعال | **نعم** — يفقد بنية الشجرة التفاعلية بالكامل (`headWordPos`, `dependentWordPositions`) |
| **5. هل ستتعطل بعض الوظائف؟** | **لا تتعطل أي وظيفة!** (`WordMorphologySection`, `RootOccurrencesSheet`, `WordIrabSection`, `inferVisibleCaseSignAr` جميعها تعمل بكفاءة أعلى) | لا تتعطل إن توفرت رؤوس الاعتماد؛ وإلا تتعطل أسهم `Head -> Dependents` في `AyahSyntaxTreeView` | تتعطل ميزة «مواضع الجذر» و«التحليل المقطعي» و«علامة الإعراب الظاهرة» | تتعطل شجرة `AyahSyntaxTreeView` إن حُذفت EQTB دون بديل شجري |
| **6. هل يمكن دمج الصرف والنحو من مصدرين مختلفين؟** | **نعم بسلاسة تامة!** لأن `MAQAM` يطابق إحداثيات `77,429` (`DIFF = 0`)، يمكن تشغيل `MAQAM` في `QuranLinguisticStore` مع أي شجرة نحو تستخدم نفس الترقيم (أو مع فصل `QuranSyntaxTreeStore` عن التبعية المباشرة) | لا يحتاج لدمج مصدرين لأنه موحّد صرفاً ونحواً | ممكن لكن غير مجدٍ بسبب فقر السمات الصرفية | نعم (دمج MAQAM للصرف + كتب الإعراب التراثية للنحو النصي) |
| **7. هل يمكن الحفاظ على المحاذاة مع `qcf_quran_lite`؟** | **نعم بنسبة 100%** (نفس محاذاة `_normalizeSkeleton` الحتمية الحالية `98.83%`، بل ويمكن تحسينها لاحقاً بوجود عمودي `tanzil_diac_uthmani` و`tanzil_diac_imlaay` داخل MAQAM!) | يحتاج اختبار محاذاة عملي على 6,236 آية | يحتاج اختبار محاذاة عملي | غير منطبق (مستوى الآية) |
| **8. هل يمكن تشغيل البيانات محلياً Offline؟** | **نعم** — يمكن ضغط الأعمدة المطلوبة من MAQAM في ملف `assets/quran/quran_morphology_maqam.tsv.gz` بحجم **`~1.1–1.5 MB`** فقط (مقابل `0.95 MB` حالياً) | **نعم** (ملف TSV/SQLite مضغوط) | **نعم** | **نعم** (موجود ويعمل حالياً) |

---

## 2. خلاصة التوافق المعماري

- **أعلى توافق معماري للصرف دون كسر أي واجهة مستخدم:** **`MAQAM` (CAMeL Lab)**؛ إذ يحافظ على جميع واجهات `UnifiedWordCardSheet` و`WordMorphologySection` و`RootOccurrencesSheet` و`AyahIrabTab` دون تغيير واجهة واحدة، ويتطابق إحداثياً `100%` (`0` فروق من أصل `77,429` كلمة)، ولا يتطلب سوى كتابة Parser جديد لوسوم CAMeL وتحديث نص `sourceAttribution` إلى `CC BY 4.0`.
- **أكبر فجوة معمارية متبقية:** **شجرة العلاقات النحوية (`AyahSyntaxTreeView`)**؛ لأن **EQTB** غير مستقل قانونياً عن QAC، و**MASAQ** يحتاج فحصاً مباشراً لملفه الخام على Mendeley للتأكد من احتوائه على عمود `headWordPos` رقمي صريح.
