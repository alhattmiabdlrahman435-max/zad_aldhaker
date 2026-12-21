# Data Dependency Map — خريطة اعتماد وظائف التطبيق على البيانات

**المشروع:** زاد الذاكر (`E:\zad_aldhaker` — الفرع `phase1-ui-redesign`)  
**تاريخ الفحص:** 2026-12-17  
**المصدر:** تتبّع مباشر للكود الإنتاجي داخل `lib/quran/`.

---

## A. تتبّع مسار بيانات الصرف (`assets/quran/quran_morphology.tsv.gz`)

1. **التحميل وفك الضغط (`QuranLinguisticStore._loadAsset`)** — [`quran_linguistic_store.dart:40-89`](file:///E:/zad_aldhaker/lib/quran/services/quran_linguistic_store.dart#L40-L89):
   - يُقرأ الملف عبر `rootBundle.load('assets/quran/quran_morphology.tsv.gz')` (مع Fallback لقراءة `File` مباشرة في اختبارات Dart).
   - يُفك الضغط متزامناً داخل `_loadAsset` عبر `utf8.decode(gzip.decode(compressed))` ويُقسّم بـ `LineSplitter()`.
2. **التخزين في الذاكرة (RAM):**
   - `_rawByWordKey`: `Map<String, String>` يربط `'surah:ayah:wordPos'` بالسلسلة الخام للمقاطع (`\x1e`/`\x1f`).
   - `_keysByRoot`: `Map<String, List<String>>` فهرس معكوس من الجذر إلى جميع مفاتيح الكلمات (`1,651` جذراً).
   - `_wordCountByAyah`: `Map<String, int>` لأعلى `wordPos` في كل آية (`6,236` آية).
3. **البحث وربط الكلمة بالسورة والآية (`getWordAnalysis`)** — [`quran_linguistic_store.dart:107-174`](file:///E:/zad_aldhaker/lib/quran/services/quran_linguistic_store.dart#L107-L174):
   - يستخرج كلمات الآية العثمانية من `QuranWordTokenHelper.getReadableUthmaniWords(surah, ayah)` (المعتمد على `qcf_quran_lite`).
   - يحوّل فهرس المصحف (`wordIndex0`) إلى فهرس 1-based (`directPos = alignedIdx0 + 1`) ويقارن الهيكل الحرفي المجرّد (`_normalizeSkeleton`) بين الكلمة المعروضة وكلمة قاعدة البيانات.
   - عند اختلاف تقسيم الكلمات، يبحث عن مطابقة هيكلية **فريدة** في نفس الآية؛ وعند التعدد أو عدم التطابق يعزل الكلمة ويُرجع `null` (لا يستخدم إزاحة `±1`).
4. **التحليل البنيوي (`QuranLinguisticParser.parseWord`)** — [`quran_linguistic_parser.dart:105-301`](file:///E:/zad_aldhaker/lib/quran/services/quran_linguistic_parser.dart#L105-L301):
   - يفكّك المقاطع (`\x1e`) وحقولها (`\x1f`) ويبني كائن `WordLinguisticAnalysis` (`wordText`, `posAr`, `root`, `lemma`, `pattern`, `grammaticalCaseAr`, `irabSummaryAr`, `morphFeaturesAr`, `segments`).
   - **اعتماد مباشر على وسوم QAC/mustafa0x:** القواميس الثابتة `_typesAr`, `_particlesAr`, `_verbFormsTri`, `_tensesAr`, `_casesAr`, `_familiesAr`, `_nounFormsAr` مرتبطة حرفياً بوسوم QAC (`N, PN, V, P, DET, ROOT:, LEM:, VF:, MOOD:, FAM:, ACT_PCPL...`).
5. **واجهات المستخدم المستهلكة:**
   - `UnifiedWordCardSheet` (تبويبا **الصرف** و**الإعراب** عبر `WordMorphologySection` و`WordIrabSection`).
   - `showRootOccurrencesSheet` (مواضع الجذر والقفز إلى الآيات عبر `findByRoot`).
   - `AyahIrabTab` (بصورة غير مباشرة عبر `QuranSyntaxTreeStore.getAyahSyntaxNodes()`).

---

## B. تتبّع مسار بيانات النحو (`assets/quran/quran_syntax_tree.tsv.gz`)

1. **التحميل والقراءة (`QuranSyntaxTreeStore._loadAsset`)** — [`quran_syntax_tree_store.dart:34-55`](file:///E:/zad_aldhaker/lib/quran/services/quran_syntax_tree_store.dart#L34-L55):
   - يقرأ `assets/quran/quran_syntax_tree.tsv.gz` عبر `rootBundle.load` -> `gzip.decode` -> `utf8.decode` -> يبني `_rawByWordKey['$surah:$ayah:$wordPos']`.
2. **استخراج الرأس والمتعلقات وتحديد العلاقة (`getAyahSyntaxNodes`)** — [`quran_syntax_tree_store.dart:98-143`](file:///E:/zad_aldhaker/lib/quran/services/quran_syntax_tree_store.dart#L98-L143):
   - **تبعية تشغيلية حرجة:** يستدعي `QuranLinguisticStore.instance.getAyahAnalyses(surah, ayah)` أولاً للحصول على قائمة كلمات الآية (`wordPos`, `wordText`, `posAr`, `root`, `grammaticalCaseAr`, `irabSummaryAr`).
   - لكل كلمة، يستخرج علاقاتها السباعية عبر `_parseEdges` -> `List<WordSyntaxEdge>` (`segmentType`, `segmentText`, `relationAr`, `relationPhraseAr`, `headWordPos`, `headText`, `headPosAr`).
   - يبني `dependentsByHead` عكسياً لكل `headWordPos > 0 && headWordPos != wordPos`.
   - يستنتج علامة الإعراب الظاهرة (`caseSignAr`) حتمياً من آخر حركة عثمانية في الكلمة مع `grammaticalCaseAr` القادم من الصرف (`inferVisibleCaseSignAr`).
3. **العرض والتنقل بين الكلمات:**
   - `AyahIrabTab` ([`ayah_irab_tab.dart`](file:///E:/zad_aldhaker/lib/quran/widgets/scholarly/ayah_irab_tab.dart)) يعرض وضعين:
     1. **`AyahSyntaxTreeView`** ([`ayah_syntax_tree_view.dart`](file:///E:/zad_aldhaker/lib/quran/widgets/scholarly/ayah_syntax_tree_view.dart)): شريط كلمات الآية التفاعلي، تلوين الكلمة المحددة والعامل (`headNode`) والمتعلقات (`depNodes`)، وزر الانتقال إلى `UnifiedWordCardSheet`.
     2. **إعراب الكلمات التفصيلي:** بطاقة لكل كلمة مع الجذر والعلاقات والانتقال لبطاقة الكلمة.
   - `WordIrabSection` ([`word_linguistic_sections.dart`](file:///E:/zad_aldhaker/lib/quran/widgets/scholarly/word_linguistic_sections.dart)) يستدعي `QuranSyntaxTreeStore.instance.getWordEdges(surah, ayah, wordPos)` لعرض العلاقات النحوية داخل بطاقة الكلمة.
4. **معالجة البيانات المفقودة:**
   - إذا كانت الآية بلا علاقات في EQTB (مثل آيات الحروف المقطعة الـ 18)، تظل العقدة موجودة (من الصرف) مع `edges = []`؛ وإذا عادت القائمة فارغة تماماً يعرض `AyahIrabTab` رسالة: `لا تتوفر بيانات إعراب وصرف لهذه الآية حالياً.`

---

## C. خريطة الاعتماد الكاملة (Data Dependency Matrix)

| Feature (الوظيفة) | Data Source (مصدر البيانات) | Fields Used (الحقول المستخدمة) | Service / Repository | UI Component | Missing Data Behavior (سلوك الغياب) |
|---|---|---|---|---|---|
| **بطاقة الكلمة الموحدة** | `qcf_quran_lite` + `tadabbur_wa_amal` + `quran_morphology` + `quran_syntax_tree` + `quran_notes` | نص الكلمة العثماني، أحكام التجويد، معاني الكلمات، الصرف، الإعراب، عدّاد الملاحظات | `QuranWordTokenHelper`, `QuranTafsirService`, `QuranLinguisticStore`, `QuranSyntaxTreeStore`, `QuranNotesStore` | `UnifiedWordCardSheet`, `WordCardHeaderBar` | كل تبويب يعرض رسالة غياب مستقلة دون تعطيل بقية التبويبات |
| **التحليل الصرفي للكلمة** | `quran_morphology.tsv.gz` | `form`, `pos`, `ROOT:`, `LEM:`, `VF:`, `PREF/SUFF`, `M/F`, `NOM/ACC/GEN`, `MOOD:`, `FAM:` | `QuranLinguisticStore` + `QuranLinguisticParser` | `WordMorphologySection` (`word_linguistic_sections.dart`) | رسالة واضحة: `لا تتوفر بيانات صرفية لهذه الكلمة حالياً.` |
| **مواضع الجذر في القرآن والقفز** | `quran_morphology.tsv.gz` + `qcf_quran_lite` | فهرس `_keysByRoot` (`ROOT:`), نص الكلمة، رقم الصفحة | `QuranLinguisticStore.findByRoot` | `showRootOccurrencesSheet` (`root_occurrences_sheet.dart`) | إخفاء زر مواضع الجذر إذا كان `root == null` أو العدّاد `0` |
| **شجرة العلاقات النحوية التفاعلية** | `quran_syntax_tree.tsv.gz` + **`quran_morphology.tsv.gz`** | `segmentType`, `segmentText`, `relationAr`, `relationPhraseAr`, `headWordPos`, `headText`, `headPosAr` + (`wordText`, `posAr`, `root`, `grammaticalCaseAr`) | `QuranSyntaxTreeStore.getAyahSyntaxNodes` + `QuranLinguisticStore` | `AyahIrabTab` + `AyahSyntaxTreeView` | عند غياب `edges` تُعرض العقدة دون أسهم عامل/متعلقات؛ وعند فراغ `nodes` تظهر رسالة عدم توفر البيانات |
| **عرض الإعراب (للكلمة وللآية)** | `quran_morphology.tsv.gz` + `quran_syntax_tree.tsv.gz` + (كتبا إعراب قابلان للتنزيل في مدير التفاسير) | `irabSummaryAr`, `grammaticalCaseAr`, `caseSignAr`, `WordSyntaxEdge` | `QuranLinguisticStore`, `QuranSyntaxTreeStore`, `QuranTafsirManagerService` | `WordIrabSection`, `AyahIrabTab`, `DynamicTafsirPacksSection` | يُعرض الملخص الصرفي إن غابت علاقات EQTB، أو رسالة غياب صريحة |
| **عرض التفاسير المدمجة والمحمّلة والمقارنة والبحث** | `tafsir_saadi.json.gz`, `quran_with_tafsir`, `app_flutter/quran_packs/*.json.gz` | `map['surah:ayah']` + بيانات الكتالوج | `QuranTafsirService`, `QuranTafsirManagerService`, `QuranTafsirPackFetcher` | `AyahDetailsSheet`, `DynamicTafsirPacksSection`, `ScholarCard`, `MushafTafsirManagerSheet` | يُرجع `null` وتُعرض بطاقة تنبيه: `لا يوجد نص مستقل لهذه الآية في هذه النسخة...` |
| **تدبر وعمل + أسباب النزول + الأحاديث** | `tadabbur_wa_amal.json.gz`, `asbab_al_nuzul.json.gz`, `hadith_per_ayah.json.gz` | `stops/directives/actions/wordMeanings`, `asbab`, `hadiths` | `QuranTafsirService` | `AyahDetailsSheet`, `ayah_details_tabs.dart` | إخفاء القسم أو عرض رسالة عدم وجود بيانات للآية |
| **تزامن الكلمات الصوتي** | `cpfair/quran-align` + `EveryAyah` MP3 | أزمنة `[startMs, endMs]` لكل كلمة | `QuranWordTimingService`, `QuranAudioService` | `MushafReaderScreen` | Fallback تلقائي إلى التقدير الزمني النسبي عند غياب ملف التوقيت |
| **تتبّع التلاوة الصوتي والبحث الصوتي** | `tilawa/bundled/model.onnx` + `ref-v3.json` | أحداث `PositionEvent` و`CheckerEvent` | `QuranVoiceRecitationService`, `QuranTilawaSessionHandler` | `MushafReaderScreen`, `QuranAudioPlayerBar` | Fallback إلى `speech_to_text` للبحث الصوتي عند تعذر Tilawa |
| **الملاحظات، سجل الأخطاء، SRS** | SQLite (`ramadan_local.db`) | `quran_notes`, `quran_mistake_history`, `quran_srs_cards` | `QuranNotesStore`, `QuranHifzAnalyticsStore` | `MushafNotesBrowserSheet`, `MushafMistakeHistorySheet`, `MushafMasteryAndResultsSheet` | حالات فارغة صريحة (Empty States) |

---

## D. تحليل التأثير (Impact Analysis)

| سيناريو التغيير | الوظائف التي تستمر دون تغيير | الوظائف المتأثرة (تتطلب تعديلاً برمجياً) | درجة الخطورة |
|---|---|---|---|
| **1. تغيير مصدر بيانات الصرف (مع الحفاظ على نفس تقسيم الكلمات)** | قراءة المصحف، التفاسير، الصوت، التتبع، الملاحظات، SRS، التجويد. | `QuranLinguisticStore._loadAsset` + `QuranLinguisticParser` (لأن وسوم `_typesAr` و`_particlesAr` و`ROOT:/LEM:/VF:/MOOD:/FAM:` مربوطة بصيغة QAC/mustafa0x). | **متوسطة** (معزولة في ملفين: `Store` + `Parser`) |
| **2. تغيير مخطط البيانات (Schema) أو صيغة الملف** | كل واجهات المستخدم (`WordMorphologySection`, `AyahSyntaxTreeView`, `RootOccurrencesSheet`) طالما حافظت النماذج `WordLinguisticAnalysis` و`AyahSyntaxTreeNode` على حقولها. | طبقة الـ Loader/Parser فقط (`quran_linguistic_store.dart`, `quran_linguistic_parser.dart`, `quran_syntax_tree_store.dart`). | **منخفضة–متوسطة** (بفضل فصل النماذج) |
| **3. تغيير تقسيم الكلمات أو معرفات الكلمات (`wordPos`)** | التفاسير (تعتمد على `surah:ayah` فقط)، الملاحظات على مستوى الآية. | **حرج:** 1) محاذاة `QuranLinguisticStore.getWordAnalysis` مع `qcf_quran_lite`. 2) **انهيار الربط بين `QuranSyntaxTreeStore` و`QuranLinguisticStore`** لأن `getAyahSyntaxNodes()` يربطهما بنفس `wordPos` ومراجع `headWordPos`! 3) `WordIrabSection` و`AyahSyntaxTreeView`. | **عالية جداً** (يتطلب جدول محاذاة حتمي أو توحيد المصدرين) |
| **4. فقدان أحد الحقول (مثل `ROOT:` أو `grammaticalCaseAr` أو `MOOD:`)** | عرض الكلمة وباقي التبويبات؛ الحقول الاختيارية (`nullable`) تختفي بأمان. | غياب `ROOT:` يعطّل ميزة «مواضع الجذر» (`RootOccurrencesSheet`)؛ غياب `grammaticalCaseAr` يعطّل استنتاج `caseSignAr` (علامة الإعراب الظاهرة) في شجرة الإعراب. | **متوسطة** |
| **5. تغيير مصدر شجرة العلاقات النحوية** | الصرف ومواضع الجذر وبطاقة الكلمة (التبويب 0 و1) والتفاسير. | `QuranSyntaxTreeStore._parseEdges` + `getAyahSyntaxNodes` + احتمال تعديل `AyahSyntaxTreeNode` إذا اختلفت بنية الرأس/العلاقات أو تحوّلت إلى جمل إعرابية نصية بدلاً من شجرة اعتمادية (Dependency Tree). | **متوسطة–عالية** |
| **6. عدم توفر بيانات إحدى الآيات** | التطبيق يعمل دون تعطل (مُختبر فعلياً على آيات الحروف المقطعة الـ 18 وآية `2:82` في النسفي). | لا يتطلب تعديلاً؛ جميع الواجهات تعالج القوائم الفارغة و`null` برسائل واضحة. | **منخفضة** |
