# التقرير 24: الإغلاق النهائي للقسمين الأول والثاني (Task 24 Final Closure)

**المشروع:** زاد الذاكر (`E:\zad_aldhaker`)  
**الفرع:** `phase1-ui-redesign`  
**تاريخ الإغلاق:** 2026-12-18  
**التقارير المرجعية الموحَّدة:** التقارير `17`, `18`, `19`, `20`, `21`, `22`, `23`.  
**القسم الثالث (مصاحف الشيخ علي النحاس):** مؤجَّل لمرحلة مستقبلية مستقلة — صفر تعديل أو دمج لملفات PDF.

---

## 1. الميزات المكتملة في هذه المهمة

### القسم الأول (روايات القراءة الكاملة)
- **التحقق من الروايات الثماني ذات النص الكامل:** حفص (QCF 604 ص) + 4 روايات SVG مطابقة للمطبوع (ورش، قالون، شعبة، الدوري عن أبي عمرو) + 3 روايات بالعارض النصي الموحّد المضبوط (السوسي، البزي، قنبل) دون اختلاق تخطيطات صفحات غير دقيقة.
- **تحديث أسماء القراء الموثقة فقط من وسوم ID3:** تحديث اسم القارئ في `kSupportedRiwayahMushafs` للراويين المثبتين فعلياً فقط (`شعبة`: الشيخ عبد الرشيد صوفي، `قنبل`: الشيخ محمد عبد الحكيم سعيد العبدالله) دون اختلاق أسماء لبقية المعرّفات.
- **فحص تغطية السور الـ114 للصوتيات (`001001.mp3..114001.mp3`):** فُحصت السور الـ114 لجميع الروايات السبع (مع توثيق `HTTP 404` حقيقي لسورة التغابن `064001.mp3` في البزي `rec/268`).
- **الرواة الاثنا عشر الباقون:** حفظ دعمهم عبر مواضع الخلاف الموثقة والصوت المتاح مع توثيق حالتهم الصريحة `MISSING` (للنص الكامل) دون اختلاق أي نص قرآني.

### القسم الثاني (القراءات العشر التفاعلية)
- **B1 — الفلترة بالقارئ والراوي:** إضافة شريط فلترة **القراء العشرة** (`كل القراء` + `kTenQaris`) فوق شريط **الرواة العشرين** في `MushafQiraatSheet` مع حفظ الاختيار بشكل متسق في `QuranQiraatStore`.
- **B2 — مقارنة راويين جنباً إلى جنب (`MushafQiraatCompareView`):** تبويب `مقارنة راويين` داخل `MushafQiraatSheet` يعرض السورة والآية ومواضع الخلاف الموثقة فقط بين أي راويين من العشرين مع تمييز `موضع خلاف` مقابل `متفقان في هذا الموضع` وأزرار استماع وحفظ Offline مستقلة لكل راوٍ.
- **B3 — تلوين مواضع الخلاف في العارض النصي للروايات:** تفعيل تمييز كلمات الخلاف الموثقة باللون البنفسجي في `RiwayahAyahRunText` (للسوسي والبزي وقنبل وعرض السور النصي) دون تعديل حرف واحد من النص القرآني العثماني، بالتوازي مع تمييز حفص القائم (`buildPageWordHighlights`).
- **B4 & B5 — خدمة صوتيات القراءات والتخزين المحلي (`QuranQiraatAudioService`):**
  - تشغيل رابط الراوي المختار فقط (`audioUrlsByRawi[rawiId]`) دون أي رجوع لحفص.
  - تخزين محلي عند الطلب (`<appDocs>/quran_packs/qiraat_audio/<deterministic_hash>`) يُعيد استخدام الملف نفسه للروابط المشتركة، ويمنع التنزيلات المكررة المتزامنة (`_inFlight`)، ويعرض نسبة التقدم ورسائل الخطأ، ويعمل **100% دون إنترنت** بعد الحفظ دون تنزيل الكتالوج تلقائياً.
- **B6 — البيانات العلمية (الطرق/الأصول والفرش/التوجيه):** التزاماً بالضوابط، لم تُختلق أي بيانات علمية غير موجودة في `qiraat.json.gz` ووُثّقت حالتها بصدق `MISSING`.

---

## 2. العوائق المتبقية (Remaining Blockers)

1. **النصوص الكاملة للرواة الـ12 (`MISSING` / `BLOCKED_BY_LICENSE`):** لا يوجد مصدر مفتوح الترخيص من مجمع الملك فهد أو Quranpedia للـ12 راوياً، ومصاحف PDF المحلية مقيدة بعبارة «لا يسمح بطبعه إلا بإذن خطي» وتجمع الراويين معاً.
2. **غياب بيانات الطرق والأصول/الفرش والتوجيه (`MISSING`):** ملف `qiraat.json.gz` يحتوي `['qiraa_text', 'rewayat']` فقط بلا حقول طرق أو تعليل.
3. **أسماء قراء Quranpedia لخمس روايات + الـ12 راوياً (`UNVERIFIED`):** نقطة `api.quranpedia.net/v1/recitations` تعيد `404`، ووسوم ID3 فارغة لغير شعبة وقنبل وخلاد.
4. **ملف صوتي مفقود لدى المصدر:** سورة التغابن `064001.mp3` في البزي (`rec/268`) تعيد `HTTP 404`.
5. **القراءة البشرية المسموعة والتدقيق السمعي البشري لكامل السور (`UNVERIFIED`):** فحص HTTP/MPEG/SHA-256 لا يثبت وحده النسبة العلمية لجميع الآيات دون مراجعة سمعية بشرية.

---

## 3. الحالة النهائية للرواة العشرين

| # | الراوي | النص الكامل | المصحف | صوت الآيات (114 سورة) | التخزين Offline | مواضع الخلاف التفاعلية | البيانات العلمية (طرق/أصول/توجيه) | الحالة الإجمالية |
|---|---|---|---|---|---|---|---|---|
| 1 | حفص عن عاصم | **COMPLETE** | **COMPLETE** (QCF 604) | **COMPLETE** | **COMPLETE** | **COMPLETE** | **MISSING** | **COMPLETE** (قسم 1) / **PARTIAL** (قسم 2) |
| 2 | قالون عن نافع | **COMPLETE** | **COMPLETE** (SVG 604) | **COMPLETE** (114/114، اسم القارئ `UNVERIFIED`) | **COMPLETE** | **COMPLETE** | **MISSING** | **PARTIAL** |
| 3 | ورش عن نافع | **COMPLETE** | **COMPLETE** (SVG 604) | **COMPLETE** (114/114، اسم القارئ `UNVERIFIED`) | **COMPLETE** | **COMPLETE** | **MISSING** | **PARTIAL** |
| 4 | شعبة عن عاصم | **COMPLETE** | **COMPLETE** (SVG 604) | **COMPLETE** (114/114، ID3: عبدالرشيد صوفي) | **COMPLETE** | **COMPLETE** | **MISSING** | **PARTIAL** |
| 5 | الدوري عن أبي عمرو | **COMPLETE** | **COMPLETE** (SVG 604) | **COMPLETE** (114/114، اسم القارئ `UNVERIFIED`) | **COMPLETE** (604/604) | **COMPLETE** | **MISSING** | **PARTIAL** |
| 6 | السوسي عن أبي عمرو | **COMPLETE** | **PARTIAL** (نصي موحّد) | **COMPLETE** (114/114، اسم القارئ `UNVERIFIED`) | **COMPLETE** | **COMPLETE** (+ تلوين نصي) | **MISSING** | **PARTIAL** |
| 7 | البزي عن ابن كثير | **COMPLETE** | **PARTIAL** (نصي موحّد) | **PARTIAL** (113/114 — `064001.mp3` = `404`) | **COMPLETE** | **COMPLETE** (+ تلوين نصي) | **MISSING** | **PARTIAL** |
| 8 | قنبل عن ابن كثير | **COMPLETE** | **PARTIAL** (نصي موحّد) | **COMPLETE** (114/114، ID3: محمد عبدالحكيم العبدالله) | **COMPLETE** | **COMPLETE** (+ تلوين نصي) | **MISSING** | **PARTIAL** |
| 9 | هشام عن ابن عامر | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/273` مستقل بالخلاف + 27 سورة `mp3quran`) | **PARTIAL** (عند الطلب) | **COMPLETE** | **MISSING** | **PARTIAL** (قسم 2) / **MISSING** (قسم 1) |
| 10 | ابن ذكوان | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/274` مستقل + 114 `mp3quran`) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 11 | خلف عن حمزة | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/277` مستقل + 114 `mp3quran`) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 12 | خلاد | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/278` مستقل، 0 في `mp3quran`) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 13 | أبو الحارث | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/279` مستقل، 0 في `mp3quran`) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 14 | الدوري عن الكسائي | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/280` مستقل + 114 `mp3quran`) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 15 | ابن وردان | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/282` مستقل بالخلاف، 0 في `mp3quran`) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 16 | ابن جمّاز | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/283` مستقل بالخلاف + 11 `mp3quran`) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 17 | رويس | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/284` مستقل بالخلاف + مشترك `mp3quran`) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 18 | روح | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/286` مستقل بالخلاف + مشترك `mp3quran`) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 19 | إسحاق | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/287` متفق مع إدريس في الدرة) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |
| 20 | إدريس | **MISSING** | **BLOCKED_BY_LICENSE** | **PARTIAL** (`rec/288` متفق مع إسحاق في الدرة) | **PARTIAL** | **COMPLETE** | **MISSING** | **PARTIAL** / **MISSING** |

---

## 4–8. ملخص التغطيات الخمس

- **تغطية النصوص (Section 4):** **8/20 `COMPLETE`** (حفص + 7 روايات Quranpedia/KFGQPC)، **12/20 `MISSING`**.
- **تغطية الصوتيات (Section 5):** 6 من 7 روايات كاملة `114/114` (`HTTP 200 > 1KB`)، والبزي `113/114` (فقدان `064001.mp3` = `404`). التدقيق السمعي البشري الكامل لـ 6,236 آية لكل رواية مصنف `UNVERIFIED`.
- **تغطية Offline (Section 6):** **COMPLETE** لحزمة `qiraat.json.gz`، ولنصوص وخطوط الروايات السبع، ولصفحات SVG المخزنة، ولـ `QuranRiwayahAudioService`، ولـ `QuranQiraatAudioService` (تخزين مقاطع مواضع الخلاف عند الطلب مع منع التكرار).
- **تغطية مواضع الخلاف (Section 7):** **COMPLETE تقنياً** (3,455 آية، 111 سورة، 5,783 موضعاً، 18,982 وجهاً، فلترة قارئ/راوي، مقارنة راويين جنباً إلى جنب، تلوين على حفص وعلى العارض النصي للروايات).
- **تغطية البيانات العلمية (Section 8):** الطرق (`الشاطبية/الدرة/الطيبة`) = **`MISSING`**، الأصول والفرش = **`MISSING`**، التوجيه والتعليل = **`MISSING`**.

---

## 9–10. نتائج الاختبارات والبناء والحوكمة

- **`flutter analyze lib/quran`:** **`No issues found!`** (`12.1s`).
- **الحوكمة:** **`OVER_500=0`**، **`PART=0`**، محرك حفص المحمي لم يُمسّ، لا Firebase، لا تعديل على PDF النحاس.
- **الاختبارات الآلية:** **`49/49 All tests passed!`** (`0` فشل):
  - `test/quran_task24_closure_test.dart` (`5/5` جديدة: تخزين `QuranQiraatAudioService`، أسماء القراء الموثقة من ID3، مقارنة راويين `MushafQiraatCompareView`، فلترة القراء وتبديل المقارنة في `MushafQiraatSheet`، وتلوين مواضع الخلاف في `RiwayahAyahRunText` دون تعديل النص).
  - `test/quran_riwayah_review_modes_test.dart` (`7/7`)
  - `test/quran_riwayah_svg_and_tasmee_test.dart` (`8/8`)
  - `test/quran_riwayah_mushaf_test.dart` (`6/6`)
  - `test/quran_phase4_qiraat_test.dart` (`1/1`)
  - `test/quran_phase3_notes_test.dart` (`2/2`)
  - `test/quran_phase2_features_test.dart` (`10/10`)
  - `test/quran_audio_review_test.dart` (`10/10`)
- **بناء APK:** **`√ Built build\app\outputs\flutter-apk\app-debug.apk`** (`44.5s`) وتثبيته على Samsung Galaxy S24 Ultra (`R5CWC4KJJ2F`). *(ملاحظة شفافة: التحقق الميداني الجديد لواجهة المقارنة على شاشة الهاتف لم يُلتقط بصورة حية لأن شاشة الهاتف كانت مقفلة وقت التثبيت؛ والواجهة مختبرة بـ Widget tests في `quran_task24_closure_test.dart`).*

---

## 11. الملفات المعدّلة والمنشأة بالضبط في المهمة 24

### ملفات جديدة
- `lib/quran/services/quran_qiraat_audio_service.dart` (175 سطراً)
- `lib/quran/widgets/sheets/mushaf_qiraat_compare_view.dart` (242 سطراً)
- `test/quran_task24_closure_test.dart` (167 سطراً)
- `docs/qiraat_final_completion/24_sections_1_2_final_closure.md`

### ملفات معدّلة
- `lib/quran/models/quran_riwayah_mushaf_models.dart` (تحديث اسمي القارئين الموثقين من ID3 لشعبة وقنبل فقط)
- `lib/quran/widgets/sheets/mushaf_qiraat_sheet.dart` (493 سطراً — فلتر القراء العشرة + تبويب مقارنة راويين + ربط `QuranQiraatAudioService`)
- `lib/quran/widgets/sheets/mushaf_qiraat_spot_card.dart` (178 سطراً — زر الحفظ Offline ومؤشر التقدم)
- `lib/quran/widgets/reader/mushaf_riwayah_text_widgets.dart` (429 سطراً — تلوين مواضع الخلاف الموثقة دون تعديل النص)
- `lib/quran/widgets/reader/mushaf_riwayah_reader_canvas.dart` (497 سطراً — الاستماع لتغيّر `QuranQiraatStore`)

---

## 12. الأعمال المتبقية التي تتطلب مصادر خارجية أو أذونات (خارج نطاق هذه المهمة)

1. الحصول على **إذن خطي صريح** قبل أي عمل على القسم الثالث (مصاحف الشيخ علي النحاس / الشيخ علي صالح).
2. توفير مصادر مفتوحة الترخيص ومدققة علمياً للنصوص الكاملة للرواة الـ12، ولبيانات الطرق والأصول والفرش والتوجيه.
3. توثيق أسماء قراء Quranpedia رسمياً واستبدال الملف المفقود `064001.mp3` في البزي (`rec/268`) بمصدر بديل موثق عند الحاجة.

**نقطة التوقف:** اكتمل إغلاق القسمين الأول والثاني بالقدر الممكن علمياً وتقنياً وقانونياً، والمشروع جاهز لقرارك المستقل حول القسم الثالث (مصاحف الشيخ علي النحاس).
