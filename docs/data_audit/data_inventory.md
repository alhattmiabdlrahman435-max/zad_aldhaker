# Data Inventory — جرد مصادر البيانات القرآنية الحالية

**المشروع:** زاد الذاكر (`E:\zad_aldhaker` — الفرع `phase1-ui-redesign`)  
**تاريخ الفحص والتحقق:** 2026-12-17  
**منهجية الفحص:** قراءة مباشرة لملفات المشروع والأصول المضغوطة (`assets/quran/`، `android/app/src/main/assets/`، `pubspec.yaml`، `ramadan_database.dart`، `quran_tafsir_catalog.dart`) وإعادة احتساب جميع الإحصاءات فعلياً دون الاعتماد على تقارير سابقة.

---

## A. البيانات الصرفية (Morphological Data)

| البند | القيمة المتحقّق منها فعلياً |
|---|---|
| **مسار الملف في التطبيق** | `assets/quran/quran_morphology.tsv.gz` |
| **بصمة SHA-256 للملف** | `207c5b42158cebcd...` (فحص فعلي في `2026-12-17`) |
| **المصدر الوسيط** | [`mustafa0x/quran-morphology`](https://github.com/mustafa0x/quran-morphology) (`quran-morphology.txt`) |
| **المصدر الأصلي** | [Quranic Arabic Corpus (QAC v0.4)](https://corpus.quran.com/download/) — Copyright © 2011 Kais Dukes (University of Leeds) |
| **الترخيص المعلن** | **المصدر الأصلي (QAC v0.4):** GNU General Public License + شروط استخدام إضافية (`CHANGING IT IS NOT ALLOWED` + إسناد ورابط `http://corpus.quran.com`). **المصدر الوسيط (`mustafa0x`):** لا يضع ملف ترخيص منفصلاً يغيّر ترخيص QAC ويصرّح أنه Fork لـ QAC v0.4. |
| **حجم الملف المضغوط / غير المضغوط** | **المضغوط (`.gz`):** `955,961` بايت (`~933.6 KB`) / **غير المضغوط:** `5,712,398` بايت (`~5.45 MB`) |
| **صيغة البيانات وبنية الملف** | ملف نصي UTF-8 مضغوط بـ GZip: كل سطر (`\n`) يمثل كلمة واحدة بصيغة `surah:ayah:wordPos\t<segments>`، وتُفصل المقاطع داخل الكلمة بمحرف `\x1e` (Record Separator)، وتُفصل حقول المقطع الواحد بمحرف `\x1f` (Unit Separator). |
| **الحقول والأعمدة الفعلية** | 1) مفتاح الموقع `surah:ayah:wordPos` (1-based) — 2) لكل مقطع (`\x1e`): `form` (نص المقطع بالتشكيل) `\x1f` `pos` (وسم قسم الكلام الأساسي) `\x1f` `features` (سمات صرفية مفصولة بـ `\|`). |
| **عدد السجلات المقطعية (Segments)** | `130,030` سجل مقطع |
| **عدد مواضع الكلمات المغطاة** | **`77,429`** كلمة عبر **`114`** سورة و**`6,236`** آية |
| **عدد الأشكال اللفظية الفريدة للكلمات** | `18,993` شكلاً مركباً فريداً |
| **التغطية الفعلية (تحليل الجذر واللمّة)** | كلمات لها جذر (`ROOT:`): **`50,268`** (`1,651` جذراً فريداً)؛ كلمات بلا جذر (حروف/ضمائر/أسماء مبنية): **`27,161`**. كلمات لها مدخل معجمي (`LEM:`): **`76,572`** (`4,776` لمّة فريدة)؛ كلمات بلا `LEM:`: **`857`**. |
| **الكلمات التي لا تمتلك تحليلاً عند الربط بالمصحف** | في اختبار المحاذاة الحتمية (`quran_phase3_alignment_verification_test.dart` مقابل `qcf_quran_lite` البالغ `77,631` كلمة معروضة): **`76,724`** كلمة مطابقة ومتحققة (`98.83%`) و**`907`** كلمات غير متطابقة/مقسّمة بشكل مختلف معزولة بـ `null` (لا يُرجع فيها التطبيق تحليلاً خاطئاً). |
| **أقسام الكلام (`pos`) الموجودة** | 3 وسوم رئيسية فقط: `N` (`63,307`)، `P` (`47,370`)، `V` (`19,353`). |
| **أنواع السمات الصرفية (`features`)** | `87` مفتاح سمة فريداً؛ أبرزها: `LEM` (`104,602`)، `ROOT` (`50,269`)، `PREF` (`28,982`)، `PRON` (`24,681`)، `VF` (`23,553`)، `SUFF` (`23,056`)، `M/F`، `ACC/GEN/NOM`، `PERF/IMPF/IMPV`، `MOOD` (`8,330`)، `FAM` (`3,879`)، `DET`، `CONJ`، `INDEF`، `PN`، `REL`، `ACT_PCPL/PASS_PCPL/VN`. |
| **آلية الربط ومعالجة اختلاف التقسيم** | الربط الأساسي بالإحداثي `surah:ayah:wordPos` (1-based) مع تحقق من الهيكل الحرفي (`_normalizeSkeleton`) ضد كلمات `qcf_quran_lite`. عند اختلاف التقسيم (مثل `يَـٰٓأَيُّهَا` كلمة واحدة في QCF مقابل كلمتين في QAC) يبحث التطبيق عن مطابقة هيكلية **فريدة** داخل الآية نفسها؛ وإذا تكررت الكلمة أو تعذر التحقق يعزلها بـ `null` دون إزاحة `±1` صامتة. |
| **التحويلات المجراة قبل الدمج** | 1) تحويل Buckwalter إلى عربي + تعديلات `mustafa0x` (`bw-to-ar.py` و`apply-changes.py`). 2) تجميع مقاطع كل كلمة في سطر واحد مفصول بـ `\x1e` و`\x1f` وضغطه بـ GZip (`quran_morphology.tsv.gz`). |

---

## B. بيانات شجرة العلاقات النحوية (Syntactic Dependency Data)

| البند | القيمة المتحقّق منها فعلياً |
|---|---|
| **مسار الملف في التطبيق** | `assets/quran/quran_syntax_tree.tsv.gz` |
| **بصمة SHA-256 للملف** | `572bbde7bcf0a516...` (فحص فعلي في `2026-12-17`) |
| **المصدر الوسيط / الأصلي** | [`NoorBayan/Quranic`](https://github.com/NoorBayan/Quranic) — Extended Quranic Treebank (**EQTB**) |
| **الترخيص المعلن** | **MIT License** (`Copyright (c) 2025 NoorBayan`) في ملف `LICENSE` بالمستودع. |
| **حجم الملف المضغوط / غير المضغوط** | **المضغوط (`.gz`):** `956,596` بايت (`~934.2 KB`) / **غير المضغوط:** `6,758,283` بايت (`~6.45 MB`) |
| **صيغة البيانات والحقول الفعلية** | كل سطر (`\n`) يمثل كلمة `surah:ayah:wordPos\t<edges>`؛ تُفصل العلاقات داخل الكلمة بـ `\x1e`، وكل علاقة تتكون من **7 حقول** مفصولة بـ `\x1f`: `1) segmentType` (`S`/`P`/`U`)، `2) segmentText`، `3) relationAr` (الدور النحوي)، `4) relationPhraseAr` (صيغة العلاقة بالعامل)، `5) headWordPos` (رقم كلمة الرأس 1-based، أو `0` لعامل مقدّر `(*)`)، `6) headText`، `7) headPosAr`. |
| **عدد السجلات / العلاقات النحوية** | **`106,781`** علاقة نحوية (`S`: `77,124`، `U` [لواحق]: `21,631`، `P` [سوابق]: `8,026`)؛ منها `6,074` علاقة برأس مقدّر (`headWordPos = 0`). |
| **عدد الكلمات والآيات المغطاة** | **`76,653`** كلمة عبر **`114`** سورة و**`6,218`** آية. |
| **الآيات والكلمات غير المغطاة في EQTB** | **`18`** آية غير موجودة في الملف (جميعها آيات الحروف المقطعة مثل `2:1`, `19:1`, `20:1`, `26:1`, `28:1`–`32:1`, `36:1`, `40:1`–`43:1`)، و**`776`** كلمة موجودة في الصرف بلا علاقات في EQTB. **`0` كلمات في EQTB خارج إحداثيات QAC.** |
| **أنواع العلاقات والأدوار النحوية** | **`115`** دوراً/علاقةً عربيةً فريدة؛ أبرزها: `متعلق` (`14,097`)، `root` (`13,664`)، `مجرور` (`12,960`)، `مفعول به` (`10,734`)، `فاعل` (`10,491`)، `مضاف إليه` (`9,810`)، `معطوف` (`5,201`)، `صلة` (`4,039`)، `صفة` (`2,983`)، `خبر` (`2,932`). |
| **بنية الرأس والمتعلقات (Head / Dependents)** | كل علاقة تخزّن `headWordPos` (الرأس/العامل)، وتُبنى قائمة المتعلقات (`dependentWordPositions`) ديناميكياً في الذاكرة أثناء `getAyahSyntaxNodes()` بجمع جميع الكلمات التي تشير إلى `wordPos` معيّن. |
| **الحقول الموروثة والتبعيات على QAC** | 1) ملف `quran_syntax_tree.tsv.gz` نفسه لا يحمل حقل `features` الصرفي من EQTB، لكنه يرث **نفس نظام ترقيم وتقسيم كلمات QAC v0.4 (`77,429` كلمة)** بالكامل (`syn_not_in_morph = 0`). 2) المصدر الأصلي EQTB يوثّق في `README.md` أن عمود `features` فيه مأخوذ من المصدر الصرفي (`Original morphological feature string (from source corpus)`). 3) برمجياً: `QuranSyntaxTreeStore.getAyahSyntaxNodes()` يعتمد وقت التشغيل على `QuranLinguisticStore` لجلب نص الكلمة والجذر والنوع والحالة الإعرابية. |
| **التحويلات المجراة قبل الدمج** | استخلاص الأعمدة السبعة العربية من ملفات EQTB، تحويل `SUFFIX` إلى الرمز `U` (بدلاً من `S` لمنع تداخل اللواحق مع الجذع)، تجميع علاقات كل كلمة في سطر واحد (`\x1e`/`\x1f`)، وضغطه بـ GZip. |

---

## C. جرد جميع البيانات القرآنية الأخرى في التطبيق (التصنيف الرباعي)

### 1) Bundled Assets — بيانات مدمجة داخل التطبيق

| المجموعة | المسار / الحزمة | المصدر | الترخيص المعلن | الحجم | طريقة التحميل والتخزين |
|---|---|---|---|---|---|
| **نص المصحف وخطوط QCF وتوزيع الصفحات والتجويد** | حزمة `qcf_quran_lite: ^0.0.6` (`pubspec.yaml`) | pub.dev (`qcf_quran_lite`) / KFGQPC | لم يُتحقق من ملف `LICENSE` داخل الحزمة في هذا الفحص (يلزم مراجعة `pub.dev` قبل النشر) | مدمجة في الحزمة | استدعاء مباشر متزامن في الذاكرة (`getVerse`, `getPageNumber`, `getWordTajweedRules`) |
| **التفسير الميسّر + الترجمة الإنجليزية (`Saheeh International`) + السجدات** | حزمة `quran_with_tafsir: ^1.0.1` (`pubspec.yaml`) | pub.dev (`quran_with_tafsir`) / KFGQPC | غير متحقق تفصيلياً من ملف ترخيص الحزمة؛ نص الميسّر إصدار KFGQPC | مدمجة في الحزمة | تحميل عبر `qwt.QuranService.instance` داخل `QuranTafsirService` |
| **تفسير السعدي** | `assets/quran/tafsir_saadi.json.gz` | تيسير الكريم الرحمن — الشيخ السعدي (`5,932` نصاً تغطي `6,182` آية) | نص مدمج (مصدر التحويل الرقمي غير موثّق بملف ترخيص مستقل) | `1,615,320` B مضغوط / `5,848,478` B غير مضغوط | `rootBundle.load` -> `gzip.decode` -> ذاكرة التطبيق (`QuranTafsirService`) |
| **القرآن تدبر وعمل** | `assets/quran/tadabbur_wa_amal.json.gz` | مركز المنهاج للإشراف والتدريب التربوي (`604` وحدات تغطي `6,236` آية) | حقوق الجهة الناشرة (غير موثّق ترخيص إعادة التوزيع التجاري) | `1,125,674` B مضغوط / `4,635,440` B غير مضغوط | `rootBundle.load` -> `gzip.decode` -> ذاكرة التطبيق (`QuranTafsirService`) |
| **صحيح أسباب النزول** | `assets/quran/asbab_al_nuzul.json.gz` | صحيح أسباب النزول — إبراهيم محمد العلي (`276` آية) | حقوق المؤلف/الناشر (غير موثّق ترخيص إعادة التوزيع التجاري) | `103,670` B مضغوط / `732,749` B غير مضغوط | `rootBundle.load` -> `gzip.decode` -> ذاكرة التطبيق |
| **الأحاديث النبوية المرتبطة بالآيات** | `assets/quran/hadith_per_ayah.json.gz` | تفسير ابن كثير ومجموعة QH (`2,407` آيات) | غير موثّق بملف ترخيص مستقل | `310,827` B مضغوط / `4,018,402` B غير مضغوط | `rootBundle.load` -> `gzip.decode` -> ذاكرة التطبيق |
| **نموذج ومرجع تتبّع التلاوة الصوتي (`Tilawa`)** | `android/app/src/main/assets/tilawa/bundled/` (`model.onnx` + `ref-v3.json`) + `tilawa_sdk` | `yazinsai/tilawa` (`E:\quran_refs\tilawa`) | **MIT License** (`Copyright (c) 2026 yazinsai`) | `model.onnx`: `24,869,045` B (~23.7 MB) + `ref-v3.json`: `8,517,268` B (~8.1 MB) | تحميل محلي عبر ONNX Runtime في الجانب الأصلي (Android Native) |
| **بيانات وصفية للسور والقراء وكتالوج التفاسير** | `quran_surah_metadata.dart`, `quran_reciters.dart`, `quran_tafsir_catalog.dart` | كود Dart ثابت (بيانات وصفية فقط بلا نصوص تفاسير) | كود المشروع | بضع كيلوبايتات | ثوابت `const` في الذاكرة |

### 2) Downloadable Data — بيانات قابلة للتنزيل من واجهة التطبيق

| المجموعة | المصدر | الترخيص المعلن | الحجم | التخزين المحلي |
|---|---|---|---|---|
| **22 تفسيراً وكتاب إعراب قابل للتنزيل** (منها ابن كثير، الطبري، القرطبي، الجلالين، المختصر، التحرير والتنوير، الرازي، النسفي، البيضاوي، الآلوسي، السيوطي، الشوكاني، العكبري، السمين الحلبي...) | `spa5k/tafsir_api` (QUL / Quran.com) و`meibassam/Quran-Data-JSON` (Quran.com / Quranpedia) عبر `cdn.jsdelivr.net` مع مرآة `raw.githubusercontent.com` | مستودعات MIT؛ النصوص موزعة بين ملكية عامة تراثية ونصوص معاصرة (تفصيلها في `licensing_assessment.md`) | `0.5 MB` – `21 MB` مضغوط لكل كتاب | `app_flutter/quran_packs/tafsir_<packId>.json.gz` + فهرسة في جدول `quran_tafsir_packs` بـ SQLite |
| **تلاوات صوتية للقراء (MP3)** | `EveryAyah` / مصادر القراء في `quran_reciters.dart` | متاح للتشغيل/التنزيل عبر `QuranAudioCacheManager` | حسب السور المحمّلة | مجلد الكاش الصوتي المحلي |
| **توقيتات الكلمات للصوت (`Word Timings`)** | [`cpfair/quran-align`](https://github.com/cpfair/quran-align) (`QuranWordTimingService`) | **MIT License** (`Copyright (c) 2016 Collin Fair`) | ملفات JSON صغيرة لكل قارئ مدعوم | كاش محلي في مساحة التطبيق |

### 3) Runtime Generated Data — بيانات تُنشأ أثناء التشغيل

| البيانات | المسؤول عن إنشائها | التخزين / دورة الحياة |
|---|---|---|
| **فهرس الجذور المعكوس (`_keysByRoot`)** و**عداد كلمات الآية (`_wordCountByAyah`)** | `QuranLinguisticStore._loadAsset()` | في الذاكرة المؤقتة (RAM) فقط؛ يُعاد بناؤه عند التشغيل |
| **قائمة المتعلقات (`dependentsByHead`)** و**علامة الإعراب الظاهرة (`inferVisibleCaseSignAr`)** | `QuranSyntaxTreeStore.getAyahSyntaxNodes()` | في الذاكرة المؤقتة (RAM) لكل آية عند الطلب |
| **لقطة تتبّع التلاوة (`RecitationTrackingSnapshot`)** ومقاييس التشخيص | `QuranTilawaSessionHandler` + `QuranVoicePageState` | في الذاكرة المؤقتة (RAM) أثناء الجلسة الصوتية فقط |
| **تشابه الآيات (`QuranSimilarityService`)** وأسئلة الاختبار الذكي (`QuranSmartQuizGenerator`) | خدمات التحليل والمراجعة | حساب لحظي في الذاكرة من نص المصحف وسجل الأخطاء |

### 4) User Generated Data — بيانات ينشئها المستخدم محلياً

| البيانات | جدول SQLite / التخزين | الخدمة المسؤولة |
|---|---|---|
| **ملاحظات الآيات والكلمات (`quran_notes`)** | SQLite (`ramadan_local.db` — جدول `quran_notes`) + دعم النسخ الاحتياطي JSON | `QuranNotesStore` |
| **سجل أخطاء التسميع التاريخي (`quran_mistake_history`)** | SQLite (`ramadan_local.db` — جدول `quran_mistake_history`) | `QuranHifzAnalyticsStore` |
| **بطاقات التكرار المتباعد (`quran_srs_cards`)** | SQLite (`ramadan_local.db` — جدول `quran_srs_cards`) | `QuranHifzAnalyticsStore` |
| **حالة حزم التفاسير المثبتة والمفعّلة والترتيب (`quran_tafsir_packs`)** | SQLite (`ramadan_local.db` — جدول `quran_tafsir_packs`) + التفسير النشط في `SharedPreferences` | `QuranTafsirManagerService` |
| **العلامات المرجعية، آخر صفحة، تقدم الختمة، تفضيلات المصحف** | `SharedPreferences` | `QuranStorageService` |
