# Phase 3 — Final Autonomous Audit & Closure Report

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)  
**Branch:** `phase1-ui-redesign`  
**Audit Date:** 2026-12-16  

---

## 1. النطاق الكامل الذي تمت مراجعته (Full Audit Scope)

تم فحص الكود الفعلي، وقاعدة البيانات المحلية، والأصول القرآنية، والواجهات، والاختبارات، وملفات التوثيق بشكل مستقل دون الاعتماد على تقارير الإنجاز السابقة:

- **وثائق المتطلبات والتخطيط:** جميع الملفات الـ 6 في `docs/phase3_research/` وجميع الملفات الـ 8 في `docs/phase3_completion/`.
- **قاعدة البيانات والنسخ الاحتياطي:** `lib/ramadan/services/ramadan_database.dart` (الترقيات `v3 -> v4 -> v5` و`exportBackupJson` / `importBackupJson`).
- **الأصول اللغوية وطبقة التحليل:** فحص فعلي لجميع السجلات الـ **77,429** في `assets/quran/quran_morphology.tsv.gz` عبر Python، ومراجعة `quran_linguistic_parser.dart` و`quran_linguistic_store.dart`.
- **مدير التفاسير:** `quran_tafsir_pack_models.dart`، `quran_tafsir_manager_service.dart`، `mushaf_tafsir_manager_sheet.dart`، `dynamic_tafsir_packs_section.dart`.
- **الملاحظات القرآنية:** `quran_notes_models.dart`، `quran_notes_store.dart`، `mushaf_note_editor_sheet.dart`، `mushaf_notes_browser_sheet.dart`، وتكاملها مع `QuranHubScreen` و`AyahContextMenu`.
- **بطاقة الكلمة ونافذة تفاصيل الآية:** `unified_word_card_sheet.dart`، `word_card_header_bar.dart`، `word_linguistic_sections.dart`، `root_occurrences_sheet.dart`، `ayah_details_sheet.dart`، `ayah_details_tabs.dart`، `ayah_irab_tab.dart`، `mushaf_reader_screen.dart`، `mushaf_reader_body.dart`، `mushaf_sheet_launchers.dart`.
- **حوكمة الملفات والتتبع:** التحقق من عدم المساس بمحرك تتبع التلاوة (`QuranTilawaEventRouter`، `QuranTilawaSessionHandler`، `QuranVoicePageState`، `QuranReviewController`)، وحد `< 500` سطر لكل ملف في `lib/quran/`، ومنع `part` / `part of`، وخلو المشروع من Firebase.

---

## 2. جميع المتطلبات التي تم فحصها وتصنيفها (25 متطلباً وظيفياً)

| المعرّف | المتطلب | الحالة النهائية | الدليل الفعلي |
|---|---|---|---|
| **IR-001** | عرض الموقع/الوظيفة الإعرابية من بيانات المصدر دون اختلاق | **مكتمل ومتحقق منه** | `quran_linguistic_parser.dart` + `word_linguistic_sections.dart` |
| **IR-002** | عرض الحالة الإعرابية (`مرفوع/منصوب/مجرور/مجزوم/مبني`) بما يشمل `MOOD:IND/SUBJ/JUS` | **مكتمل ومتحقق منه** | تم إصلاح 8,330 فعلاً مضارعاً + اختبار `2:21:11` |
| **IR-003** | العامل النحوي وعلاقات التبعية البعيدة (شجرة الإعراب البصرية) | **منفذ جزئياً (قيد مصدر بيانات)** | العوامل الملتصقة (`حروف الجر/النصب`) مكتملة؛ شجرة التبعية البعيدة غير متوفرة في `quran-morphology.txt` |
| **IR-004** | ملخص إعراب وصرف للكلمة + للآية كاملة داخل `AyahDetailsSheet` | **مكتمل ومتحقق منه** | إضافة تبويب `الإعراب` (`ayah_irab_tab.dart`) + اختبار Widget |
| **IR-005** | حسم ترخيص مصدر بيانات الصرف والإعراب للنشر التجاري | **متعذر/بانتظار قرار ترخيص** | `quran_morphology.tsv.gz` مشتق من QAC v0.4 (GNU GPL) |
| **MR-001** | الجذر، المدخل المعجمي، الوزن، ونوع الكلمة | **مكتمل ومتحقق منه** | `quran_phase3_features_test.dart` |
| **MR-002** | التحليل المقطعي والسمات الصرفية (`M/F`, `FAM:*`, `PGNs`, `VF:*`) | **مكتمل ومتحقق منه** | تم إصلاح 16,982 اسماً (`M/F`) و3,879 كلمة (`FAM:*`) والضمائر المتصلة |
| **MR-003** | النقر على الجذر -> قائمة المواضع -> قفز مباشر إلى الآية في المصحف | **مكتمل ومتحقق منه** | تم إصلاح غياب `onJumpToAyah` في `mushaf_reader_screen.dart` |
| **MR-004** | محاذاة حتمية `(surah, ayah, word_index)` لـ 114 سورة / 6,236 آية دون `±1` صامت | **مكتمل ومتحقق منه** | `76,724 / 77,631` (`98.83%`) موثّقة و`907` معزولة نظيفاً كـ `null` |
| **WC-001** | بطاقة كلمة موحدة تعمل في وضعي QCF والتجويد مع تنقل بين كلمات الآية | **مكتمل ومتحقق منه** | تفعيل دائم من `AyahContextMenu` + أزرار تنقل بين كلمات الآية |
| **WC-002** | الحفاظ على النص العثماني، نطق الكلمة، أحكام التجويد، ومعاني تدبر | **مكتمل ومتحقق منه** | `unified_word_card_sheet.dart` + `word_card_header_bar.dart` |
| **WC-003** | أقسام RTL واضحة + شارة ملاحظات + زر التفسير الكامل للآية | **مكتمل ومتحقق منه** | اختبار Widget في `quran_phase3_features_test.dart` |
| **WC-004** | عدم مقاطعة وضع المراجعة والتسميع عند النقر على الكلمات المخفية/الخاطئة | **مكتمل ومتحقق منه** | اختبارات `quran_audio_review_test.dart` و9 حزم تتبع ناجحة |
| **TM-001** | الحفاظ على التفاسير المدمجة (السعدي، الميسر، تدبر، أسباب، أحاديث، الترجمة) | **مكتمل ومتحقق منه** | `qibla_quran_test.dart` (`Ayah scholarly sheet`) ناجح |
| **TM-002** | نافذة مدير التفاسير من القائمة الجانبية ومن `AyahDetailsSheet` | **مكتمل ومتحقق منه** | `mushaf_tafsir_manager_sheet.dart` + `dynamic_tafsir_packs_section.dart` |
| **TM-003** | تنزيل ذري + فحص سلامة + إلغاء + حذف + تفعيل/تعطيل + ترتيب + إشعار فشل + ترخيص | **مكتمل ومتحقق منه** | تم إصلاح إشعار الفشل وعرض الترخيص وحالة تعطيل كل التفاسير |
| **TM-004** | التبديل السلس بين التفاسير المفعّلة وعرضها معاً داخل `AyahDetailsSheet` | **مكتمل ومتحقق منه** | `dynamic_tafsir_packs_section.dart` |
| **TM-005** | بحث نصي دون إنترنت في التفاسير المثبتة مع تطبيع عربي وقفز للآية | **مكتمل ومتحقق منه** | تم إصلاح التطبيع العربي وتمرير `onJumpToAyah` من `AyahDetailsSheet` |
| **TM-006** | إظهار المصدر والإصدار والترخيص مع إبقاء نص التفسير دون تعديل | **مكتمل ومتحقق منه** | `dynamic_tafsir_packs_section.dart` + `mushaf_tafsir_manager_sheet.dart` |
| **QN-001** | إنشاء وتعديل وحذف ملاحظات الآيات والكلمات | **مكتمل ومتحقق منه** | `quran_phase3_notes_test.dart` |
| **QN-002** | الوسوم العربية + وسوم مخصصة + التثبيت | **مكتمل ومتحقق منه** | `quran_phase3_notes_test.dart` |
| **QN-003** | حفظ دائم محلي في SQLite مع الفهارس | **مكتمل ومتحقق منه** | `ramadan_database.dart` v4/v5 + `quran_notes_store.dart` |
| **QN-004** | متصفح الملاحظات من القائمة الجانبية ومن `QuranHubScreen` مع البحث والقفز | **مكتمل ومتحقق منه** | تم ربطه بـ `QuranHubScreen` مع `onJumpToAyah` |
| **QN-005** | شارة عدّاد ملاحظات خفيفة في `AyahContextMenu` و`UnifiedWordCardSheet` | **مكتمل ومتحقق منه** | شارات متزامنة تقرأ من ذاكرة `QuranNotesStore` دون استعلام SQLite داخل `build()` |
| **QN-006** | شمول `quran_notes` في النسخ الاحتياطي والاستعادة JSON | **مكتمل ومتحقق منه** | اختبار Round-Trip فعلي في `quran_phase3_features_test.dart` |

---

## 3. قائمة النواقص التي تم اكتشافها أثناء التدقيق الفعلي

1. **فقدان إعراب 8,330 فعلاً مضارعاً (`MOOD:IND`, `MOOD:SUBJ`, `MOOD:JUS`):** كان المحلل يبحث عن `JUS`/`SUBJ` المجردة دون بادئة `MOOD:`، مما أخفى الحالة الإعرابية لجميع الأفعال المضارعة.
2. **فقدان تذكير وتأنيث 16,982 اسماً (`M`, `F`):** كان التعبير النمطي في `_decodePgn` يشترط وجود رمز العدد `[SDP]` دائماً فأسقط الوسوم المفردة `M` و`F`.
3. **إهمال وسوم العائلات النحوية (`FAM:إِنّ`, `FAM:كَان`, `FAM:كَاد` — 3,879 كلمة) وسمات الضمائر المتصلة (`SUFF`).**
4. **تعطل القفز من مواضع الجذر في وضع التجويد:** لم يكن `mushaf_reader_screen.dart` يمرر `onJumpToAyah` إلى `showWordTajweedSheet`.
5. **تعطل القفز من بحث التفاسير عند فتح مدير التفاسير من `AyahDetailsSheet`:** لم يكن `dynamic_tafsir_packs_section.dart` يمرر `onJumpToAyah`.
6. **عدم وجود تنقل بين كلمات الآية داخل `UnifiedWordCardSheet` واختفاء زر `بطاقة الكلمة` عند اختيار الآية فقط (`selectedWordIndex == null`).**
7. **غياب تبويب الإعراب الكامل للآية داخل `AyahDetailsSheet` (`IR-004`)** رغم جاهزية `QuranLinguisticStore.getAyahAnalyses`.
8. **عدم وجود وصول لمتصفح الملاحظات من `QuranHubScreen` (`QN-004`) وعدم وجود شارة عدد الملاحظات في `AyahContextMenu` و`UnifiedWordCardSheet` (`QN-005`).**
9. **عيوب UX في مدير التفاسير:** غياب إشعار فشل/نجاح التنزيل، غياب عرض الترخيص، رسالة بحث فارغة مضللة عند عدم وجود نتائج، وبقاء التفاسير القديمة ظاهرة عند تعطيل جميع التفاسير، والبحث الحساس للتشكيل والهمزات.
10. **غياب اختبار Round-Trip لنسخ واستعادة `quran_notes` في JSON.**
11. **قيود خارجية موثقة:** عدم وجود أقواس شجرة التبعية البعيدة في `quran-morphology.txt` (`IR-003`)، واعتبار ترخيص GNU GPL لـ QAC v0.4 (`IR-005`).

---

## 4. النواقص التي تم إصلاحها بالكامل

تم إصلاح **جميع النواقص الـ 10 القابلة للتنفيذ** (النقاط 1 إلى 10 أعلاه) واختبارها فعلياً:
- ترقية `QuranLinguisticParser` لدعم `MOOD:*` و`FAM:*` و`M/F` المفردة وسمات الضمائر المتصلة.
- تمرير `onJumpToAyah` بالكامل عبر `mushaf_reader_screen.dart` و`mushaf_sheet_launchers.dart` و`ayah_details_sheet.dart` و`ayah_details_tabs.dart` و`dynamic_tafsir_packs_section.dart`.
- إضافة `WordCardHeaderBar` مع تنقل بين كلمات الآية (`١/٤` ← `٢/٤`) وشارة ملاحظات فورية.
- إنشاء `AyahIrabTab` ودمجه كتبويب خامس (`الإعراب`) في `AyahDetailsSheet`.
- ربط `MushafNotesBrowserSheet` في `QuranHubScreen` وإضافة شارة الملاحظات في `AyahContextMenu` مع كاش متزامن في `QuranNotesStore` (صفر استعلامات SQLite داخل `build()`).
- تطبيع البحث العربي في `QuranTafsirManagerService` مع الحفاظ على النص الأصلي غير المعدّل، وإضافة إشعارات التنزيل وعرض الترخيص وحالة الفراغ في `MushafTafsirManagerSheet` و`DynamicTafsirPacksSection`.

---

## 5. النواقص التي تعذر إصلاحها وأسبابها

1. **شجرة العلاقات النحوية البصرية بين الكلمات المتباعدة (`IR-003` — جزئي):** ملف `quran-morphology.txt` لا يحتوي على بيانات `head_word_pos` للعلاقات النحوية البعيدة؛ ووفقاً لقاعدة عدم اختلاق الإعراب، لم يتم توليد شجرة تخمينية.
2. **ترخيص GNU GPL لبيانات الصرف (`IR-005`):** يتطلب قراراً قانونياً من مالك المشروع قبل النشر التجاري المغلق على المتاجر (إما الالتزام بـ GPL أو استبدال `quran_morphology.tsv.gz` ببيانات MASAQ بترخيص CC-BY).
3. **العزل الحتمي لـ `907` كلمة (`1.17%`) بسبب فروق تقسيم الرسم العثماني:** تم الإبقاء على عزلها كـ `null` التزاماً بقاعدة منع المطابقة التقريبية الصامتة.

---

## 6. الملفات المعدّلة والمضافة خلال هذا التدقيق

- **ملفات جديدة:**
  - `lib/quran/widgets/scholarly/ayah_irab_tab.dart` (162 سطراً)
  - `lib/quran/widgets/scholarly/word_card_header_bar.dart` (201 سطراً)
  - `docs/phase3_completion/phase3_final_audit_and_closure.md`
- **ملفات معدّلة:**
  - `lib/quran/services/quran_linguistic_parser.dart` (301 سطراً)
  - `lib/quran/services/quran_tafsir_manager_service.dart` (399 سطراً)
  - `lib/quran/services/quran_notes_store.dart` (217 سطراً)
  - `lib/quran/widgets/scholarly/dynamic_tafsir_packs_section.dart` (203 أسطر)
  - `lib/quran/widgets/scholarly/ayah_details_tabs.dart` (343 سطراً)
  - `lib/quran/widgets/scholarly/ayah_details_sheet.dart` (489 سطراً)
  - `lib/quran/widgets/scholarly/unified_word_card_sheet.dart` (230 سطراً)
  - `lib/quran/widgets/scholarly/word_linguistic_sections.dart` (294 سطراً)
  - `lib/quran/widgets/sheets/mushaf_tafsir_manager_sheet.dart` (395 سطراً)
  - `lib/quran/widgets/reader/ayah_context_menu.dart` (453 سطراً)
  - `lib/quran/widgets/reader/mushaf_reader_body.dart` (240 سطراً)
  - `lib/quran/screens/mushaf_sheet_launchers.dart` (236 سطراً)
  - `lib/quran/screens/mushaf_reader_screen.dart` (431 سطراً)
  - `lib/quran/screens/quran_hub_screen.dart` (454 سطراً)
  - `test/quran_phase3_features_test.dart`

---

## 7. نتائج الاختبارات

- **حزمة اختبارات القرآن والتوافق الكاملة (15 ملف اختبار + `Ayah scholarly sheet`):** **73 / 73 اختباراً ناجحاً** (`EXIT_CODES: suite=0 scholarly=0`).
- **اختبارات المراحل السابقة والتتبع (9 ملفات + `quran_audio_review_test.dart` + `quran_phase2_features_test.dart`):** ناجحة 100% دون أي تراجع.
- **ملاحظة صادقة:** لم تتغير الـ 4 اختبارات Timeout القديمة خارج وحدة القرآن (`DhulHijjah`, `MainWrapper`, `PrayerMonitorScreen`).

---

## 8. نتائج التحليل الساكن وحوكمة الملفات

- `flutter analyze` على جميع الملفات المعدّلة والمضافة و`lib/quran/` و`ramadan_database.dart`: **`No issues found!`**.
- عدد الملفات التي تبلغ أو تتجاوز 500 سطر في `lib/quran/`: **`0` (`OVER_500=0`)**.
- عدد استخدامات `part` / `part of` في `lib/quran/`: **`0` (`PART_COUNT=0`)**.
- استخدام Firebase: **`0`**.
- تعديلات على محرك تتبع التلاوة: **`0`**.

---

## 9. نتائج التحقق من البيانات والتراخيص

- **محاذاة الكلمات (114 سورة / 6,236 آية):** `76,724 / 77,631` كلمة موثّقة حتمياً (**98.83%**)، و`907` كلمة (`1.17%`) معزولة نظيفاً كـ `null` دون أي `±1` صامت.
- **التغطية اللغوية:** جميع الوسوم في 77,429 كلمة (`MOOD:*`, `VF:1..11`, `FAM:*`, `M/F/D`, `1/2/3`, `S/D/P`, `PREF/SUFF`) أصبحت مقروءة ومترجمة بدقة.
- **التراخيص:** موثقة بالكامل في `data_sources_and_licenses.md` (مع التنبيه الصريح على GNU GPL لبيانات QAC v0.4).

---

## 10. حالة بناء APK والتثبيت على الجهاز

- **البناء (`flutter build apk --debug`):** ناجح في `52.8s` — الحجم: **`323.08 MB`** — المسار: `build/app/outputs/flutter-apk/app-debug.apk`.
- **التثبيت والتشغيل على الجهاز الفعلي (`R5CWC4KJJ2F`):** تم التثبيت بنجاح (`adb install -r` -> `Success`) وتشغيل التطبيق (`com.zadaldhaker.app`) على الهاتف.

---

## 11. نسبة الإنجاز الفعلية (مبنية على المتطلبات المتحققة)

- **المتطلبات الوظيفية المكتملة والمتحقق منها:** **23 / 25** (**92.0%**).
- **المتطلبات المنفذة جزئياً بسبب قيد مصدر بيانات خارجي (`IR-003`):** **1 / 25** (**4.0%**).
- **المتطلبات المعلقة على قرار ترخيص خارجي (`IR-005`):** **1 / 25** (**4.0%**).
- **المتطلبات القابلة للتنفيذ والمتبقية داخل النطاق:** **0 / 25** (**0.0%**).
