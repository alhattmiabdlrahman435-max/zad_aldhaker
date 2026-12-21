# 05 — مراجعة التوافق المعماري وفصل الاعتماديات (Architecture Compatibility Review)

**تاريخ الفحص:** 2026-12-17  
**الملفات المفحوصة مباشرةً (دون أي تعديل):**
- [`quran_linguistic_parser.dart`](file:///E:/zad_aldhaker/lib/quran/services/quran_linguistic_parser.dart)
- [`quran_linguistic_store.dart`](file:///E:/zad_aldhaker/lib/quran/services/quran_linguistic_store.dart)
- [`quran_syntax_tree_store.dart`](file:///E:/zad_aldhaker/lib/quran/services/quran_syntax_tree_store.dart)
- [`ayah_irab_tab.dart`](file:///E:/zad_aldhaker/lib/quran/widgets/scholarly/ayah_irab_tab.dart)
- `assets/quran/quran_morphology.tsv.gz` و`assets/quran/quran_syntax_tree.tsv.gz`

---

## الإجابات المباشرة على الأسئلة المعمارية الثمانية

### 1. هل يمكن استبدال مصدر الصرف دون تغيير واجهة بطاقة الكلمة؟
- **نعم (`VERIFIED`)** — طالما استمرت `QuranLinguisticStore.getWordAnalysis()` في إرجاع كائن `WordLinguisticAnalysis` نفسه؛ فواجهتا `WordMorphologySection` و`RootOccurrencesSheet` لا تعرفان شيئاً عن صيغة الملف الخام أو وسوم QAC. التعديل يقتصر على `QuranLinguisticStore._loadAsset()` واستبدال/توسيع `QuranLinguisticParser`.

### 2. هل يمكن استبدال مصدر النحو دون تغيير واجهة شجرة العلاقات؟
- **مشروط (`PARTIALLY VERIFIED`)** — لا يمكن الإبقاء على `AyahSyntaxTreeView` دون تعديل إلا إذا وفّر المصدر البديل **`headWordPos` رقمياً صريحاً** (شجرة اعتمادية موجهة). أما إذا كان البديل مسطّحاً مثل `MASAQ` (أدوار نحوية دون `headWordPos`) أو نصياً مثل كتب الإعراب، فستحتاج واجهة `AyahIrabTab` إلى تبديل العرض من شجرة أسهم إلى قائمة أدوار أو بطاقة نصية.

### 3. هل توجد تبعية مباشرة بين الصرف والنحو؟
- **نعم — تبعية تشغيلية صلبة (`VERIFIED`)** في [`quran_syntax_tree_store.dart:102-142`](file:///E:/zad_aldhaker/lib/quran/services/quran_syntax_tree_store.dart#L102-L142):
  - تستدعي `QuranSyntaxTreeStore.getAyahSyntaxNodes()` الدالة `QuranLinguisticStore.instance.getAyahAnalyses(surah, ayah)` لبناء قائمة كلمات الآية وتعبئة `wordText`, `posAr`, `root`, `grammaticalCaseAr`, `caseSignAr`, `morphSummaryAr`.
  - وإذا أُعيدت قائمة `analyses` فارغة، تعيد `getAyahSyntaxNodes()` قائمة فارغة حتى لو كانت بيانات `quran_syntax_tree.tsv.gz` موجودة بالكامل!

### 4. هل يمكن فصل حزم الصرف والنحو؟
- **نعم مستقبلاً، لكن ليس بالكود الحالي كما هو (`VERIFIED`):** لفصلهما بأمان، يجب أن يقرأ `QuranSyntaxTreeStore` قائمة كلمات الآية من نص المصحف (`qcf_quran_lite`) أو من ملف النحو نفسه، ويجعل إثراء الصرف (`root`, `posAr`, `grammaticalCaseAr`) **اختيارياً (`nullable`)** بدلاً من اشتراطه لبناء العقد.

### 5. هل يمكن تشغيل التحليل الصرفي دون توفر شجرة نحوية؟
- **نعم بالكامل (`VERIFIED`):** `QuranLinguisticStore` و`WordMorphologySection` و`RootOccurrencesSheet` لا تستدعي `QuranSyntaxTreeStore` إطلاقاً. حتى داخل `WordIrabSection`، إذا أعادت `getWordEdges()` قائمة فارغة فإنه يعرض `irabSummaryAr` من الصرف بأمان دون تعطل.

### 6. هل توجد بيانات مشتركة تجعل فصل المصدرين غير آمن؟
- **نعم — إحداثي `wordPos` (`1-based`) (`VERIFIED`):** كل علاقة في `quran_syntax_tree.tsv.gz` تخزّن `headWordPos` رقمياً معتمداً على ترقيم QAC البالغ `77,429` كلمة. إذا استُبدل الصرف بمصدر ذي تقسيم مختلف (مثل `MASAQ` البالغ `77,408` كلمة) مع إبقاء `EQTB` (`77,429`)، **فستنحرف أسهم `headWordPos` إلى كلمات خاطئة داخل الآية نفسها!**

### 7. ما مخاطر فقدان البيانات عند التحويل؟
- تحويل `MAQAM` → `WordLinguisticAnalysis`: فقدان قصّ المقاطع العثمانية الحرفي (`بِ` + `سْمِ`) وفقدان `VF:1..10` و`FAM:إِنّ/كَان` الصريحتين.
- تحويل `MASAQ` → `AyahSyntaxTreeNode`: فقدان بنية الرأس والمتعلقات (`headWordPos`, `dependentWordPositions`) والعوامل المقدّرة `(*)`.
- تحويل `QuranMorph` → `WordLinguisticAnalysis`: فقدان الجذر المباشر، التحليل المقطعي، الضمائر، الحالة الإعرابية، وتصريف الأفعال.

### 8. هل توجد حاجة إلى Schema موحد مستقل عن مصدر البيانات؟
- **نعم بقوة (`VERIFIED`):** يُنصح مستقبلاً (عند الموافقة على التنفيذ) بتثبيت عقد داخلي مستقل (`CanonicalQuranWordSchema`) يفصل بين:
  1. **طبقة المصحف المرجعية** (`surah:ayah:qcfWordIndex` مع جدول محاذاة صريح).
  2. **طبقة الصرف المستقلة** (مع حقل `sourceId` و`licenseNotice` ديناميكي بدلاً من `const sourceAttribution` الثابت).
  3. **طبقة النحو الاختيارية** (تدعم كلاً من: `DependencyTree`، `FlatSyntacticRoles`، و`ClassicalIrabProse`).
