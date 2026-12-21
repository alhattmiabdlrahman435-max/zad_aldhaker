# تقرير التحقق الميداني والآلي — عارض القراءة الكاملة للروايات السبع (Phase 4)

**التاريخ:** 2026-12-17  
**المسار:** `E:\zad_aldhaker`  
**الفرع:** `phase1-ui-redesign`  
**الجهاز المختبر:** Samsung Galaxy S24 Ultra (`R5CWC4KJJ2F` — `com.zadaldhaker.app`)

---

## 1. ملخص البنية والتنفيذ

تم بناء عارض مستقل تماماً لقراءة القرآن الكريم كاملاً بسبع روايات متواترة (إضافةً إلى مصحف حفص الافتراضي دون أي تعديل عليه أو على محرك التتبع الصوتي):

| الرواية | ID | الراوي في `qiraat` | عدّ الآي | عدد الآيات | تخطيط الصفحات | ملف النص والخط |
|---|---:|---|---|---:|---|---|
| ورش عن نافع | 4 | 2 | المدني الأخير | 6,214 | موافق للمطبوع (604 ص) | `mushaf_4.json.gz` + `font_4.ttf` (`UthmanicWarsh-v-3.0.ttf`) |
| قالون عن نافع | 7 | 1 | المدني الأخير | 6,214 | موافق للمطبوع (604 ص) | `mushaf_7.json.gz` + `font_7.ttf` (`UthmanicQaloun-v-3.0.ttf`) |
| شعبة عن عاصم | 9 | 9 | الكوفي | 6,236 | موافق للمطبوع (604 ص) | `mushaf_9.json.gz` + `font_9.ttf` (`UthmanicShubah-v-3.0.ttf`) |
| الدوري عن أبي عمرو | 6 | 5 | المدني الأول | 6,218 | موافق للمطبوع (604 ص) | `mushaf_6.json.gz` + `font_6.ttf` (`UthmanicDouri_V20.ttf`) |
| السوسي عن أبي عمرو | 10 | 6 | المدني الأول | 6,218 | نصي مضبوط (تنبيه واضح) | `mushaf_10.json.gz` + `font_10.ttf` (`UthmanicSousi-v-3.0.ttf`) |
| البزي عن ابن كثير | 5 | 3 | المكي | 6,220 | نصي مضبوط (تنبيه واضح) | `mushaf_5.json.gz` + `font_5.ttf` (`UthmanicBazzi-v-3.0.ttf`) |
| قنبل عن ابن كثير | 8 | 4 | المكي | 6,221 | نصي مضبوط (تنبيه واضح) | `mushaf_8.json.gz` + `font_8.otf` (`UthmanicQumbul1Ver05.otf`) |

---

## 2. الملفات المنشأة والمعدلة

- **ملفات جديدة:**
  - `lib/quran/models/quran_riwayah_mushaf_models.dart`
  - `lib/quran/services/quran_riwayah_mushaf_store.dart`
  - `lib/quran/widgets/reader/mushaf_riwayah_ayah_bar.dart`
  - `lib/quran/widgets/reader/mushaf_riwayah_text_widgets.dart`
  - `lib/quran/widgets/reader/mushaf_riwayah_reader_canvas.dart`
  - `lib/quran/widgets/sheets/mushaf_riwayah_picker_sheet.dart`
  - `test/quran_riwayah_mushaf_test.dart`
- **ملفات الربط UI والحراسة:**
  - `lib/quran/widgets/reader/mushaf_reader_body.dart`
  - `lib/quran/screens/mushaf_reader_screen.dart`
  - `lib/quran/screens/mushaf_sheet_launchers.dart`
  - `lib/quran/widgets/navigation/mushaf_tools_sidebar.dart`
  - `lib/quran/widgets/sheets/mushaf_qiraat_sheet.dart`
  - `lib/quran/widgets/sheets/mushaf_sources_licenses_sheet.dart`
- **ملفات محمية لم تُعدَّل:** `mushaf_page_canvas.dart`, `mushaf_surah_list_canvas.dart`, `quran_voice_recitation_service.dart`, `quran_review_controller.dart`.

---

## 3. نتائج التحقق الآلي والحوكمة

- **حوكمة الملفات:** `GOV: TOTAL_DART=109, OVER_500=0, PART_COUNT=0`.
- **التحليل الساكن (`flutter analyze lib/quran/ test/quran_riwayah_mushaf_test.dart`):** `No issues found!`.
- **الاختبارات الآلية (`flutter test test/quran_riwayah_mushaf_test.dart test/quran_phase4_qiraat_test.dart`):** `8/8 All tests passed!` (شملت التحقق من سلامة الحزم السبع الرسمية كاملة: 114 سورة، 604 صفحات، والأعداد الدقيقة للآيات دون أي نقص أو خلط).

---

## 4. نتائج الاختبار الميداني على الهاتف (`R5CWC4KJJ2F`)

1. **تنزيل الحزم الـ7 والخطوط العثمانية:** تم تنزيل جميع الملفات الـ14 على الجهاز (`~4.6 MB` إجمالاً) داخل `app_flutter/quran_packs/riwayah_mushafs/` مع التحقق من ترويسات `TTF`/`OTF` وصحة عدد السور والآيات.
2. **صحة الرسم والضبط وترقيم الآيات:**
   - **ورش، قالون، شعبة، السوسي، البزي** (`-v-3.0.ttf`): عرضت جميع العلامات الخاصة بالإمالة والنقل والصلة وصلة ميم الجمع بدقة تامة، مع شارات آيات مركزية `\u06DD` مطابقة تماماً لعدّ الرواية (مثل: البقرة `٢٨٥ آية` في ورش/قالون/السوسي/البزي مقابل `٢٨٦ آية` في شعبة).
   - **الدوري (`V20`) وقنبل (`Ver05 .otf`)**: كشف الفحص البصري عن اختلاف معالجة `\u06DD` في الإصدارين الأقدم، وتم معالجتهما بعرض فواصل قرآنية نظيفة `﴿١﴾` تضمن تطابق الترقيم ووضوح القراءة دون دوائر مزدوجة أو انزياح.
3. **تنبيه اختلاف التخطيط:** ظهر التنبيه الأصفر التوضيحي لروايات **السوسي، البزي، قنبل** (`تخطيط نصي مضبوط بالرسم العثماني (لا يطابق توزيع أسطر المصحف المطبوع)`) ولم يظهر لروايات **ورش، قالون، شعبة، الدوري**.
4. **التلاوة الصوتية المتوافقة:** تم اختبار `استماع (ورش)` فبدأ البث الصوتي لآية ورش وتحوّل الزر إلى `إيقاف (ورش)`.
5. **الربط مع التفسير والإعراب:** عند النقر على آية `١٠` في ورش (البقرة) ثم فتح **التفسير**، فُتحت البطاقة على `سورة البقرة — الآية ١١` الموافقة في حفص تلقائياً عبر `number_in_hafs`.
6. **حارس حفص للتسميع والتتبع الصوتي:** عند محاولة تشغيل المراجعة/التتبع الصوتي أثناء تفعيل ورش، مُنع التشغيل وظهرت رسالة `التسميع والتتبع الصوتي مصممان لرواية حفص فقط — عُد إلى حفص لتشغيل التسميع.`
7. **العودة إلى حفص واستمرار البيانات دون إنترنت:**
   - العودة بضغطة واحدة لزر `حفص` أعادت مصحف حفص الكامل بالتجويد وتظليل القراءات على الصفحة نفسها.
   - بعد فصل `WiFi` وبيانات الهاتف وإغلاق التطبيق قسرياً (`Cold Restart`) على رواية **الدوري عن أبي عمرو**، استعاد التطبيق مصحف الدوري وخطه العثماني وموضعه (`ص ٢`) فوراً دون إنترنت ودون وميض لحفص.
