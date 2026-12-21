# Task 29 — Interactive Ayah Layer for Qaloon Original Pages

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)  
**Branch:** `phase1-ui-redesign`  
**Date:** 2026-12-18  
**Device Verified:** Samsung Galaxy S24 Ultra (`SM_S928B`, ADB `R5CWC4KJJ2F`, 1440×3120)  
**Target Mushaf (Exclusive):** مصحف قالون من الشاطبية والطيبة — الشيخ علي بن محمد توفيق النحاس

---

## 1. تدقيق بيانات `ayah_markers` في `m1_extracted.json`

تم فحص جميع العلامات عبر [audit_task29_ayah_markers.py](file:///E:/zad_aldhaker/tools/ali_alnahhas_pilot/audit_task29_ayah_markers.py):

| المؤشر | القيمة الفعلية |
|---|---:|
| إجمالي علامات `ayah_markers` الخام | **6,239** |
| العلامات ذات إحداثيات `bbox` صالحة داخل حدود الصفحة | **6,239 / 6,239** (`0` خارج الحدود) |
| الآيات الفريدة المربوطة بتسلسل كوفي سليم (`(surah, ayah)`) | **6,219 / 6,236** (**99.73%** تغطية) |
| العلامات المكررة | **0** |
| الآيات المفقودة من العلامات | **17** آية فقط (مثل `2:115`, `4:4`, `8:10`) بسبب تقلّب طفيف في ترتيب قراءة سطر واحد — **لم تُخمَّن إحداثياتها** |
| متوسط أبعاد `bbox` لشارة رقم الآية | `31.7 × 31.5` pt |
| التداخل مع عمود الهوامش الجانبية بعد قص الحافة اليمنى عند `0.700W` وتحريك عمود الهوامش إلى `0.705W` | **0 تداخل** (`260` علامة قرب الحافة اليمنى تم قص حافتها بأمان دون فقدان النقر) |

---

## 2. نطاق التفاعل المعتمد: النقر على رقم الآية فقط (وليس كامل الآية)
- تم تفعيل **النقر على شارة رقم الآية (`ayah_markers`) فقط** بدائرة تفاعلية دقيقة ومتزامنة داخل `InteractiveViewer` (تبقى متطابقة عند التكبير حتى `4×` والتحريك وتبديل الصفحات).
- **دراسة التفاعل مع كامل نص الآية (المرحلة 4):** بفحص `m1_extracted.json` ثبت عدم وجود خريطة مكانية (`PDF Page → Surah → Ayah → Line → Text Bounding Boxes`) لنصوص الآيات بالكامل (لأن خط المتن في PDF بلا `ToUnicode` سليم). والتزاماً بالضوابط العلمية والهندسية، **لم يُنفّذ النقر التخمينـي على كامل نص الآية** واقتصرنا على شارات أرقام الآيات الـ6,219 الموثّقة.

---

## 3. الوظائف التي تم ربطها فعلياً (إعادة استخدام خدمات التطبيق الموجودة)

عند النقر على رقم أي آية تفتح نافذة [nahhas_ayah_action_sheet.dart](file:///E:/zad_aldhaker/lib/quran/widgets/sheets/nahhas_ayah_action_sheet.dart) متصلة مباشرة بوظائف التطبيق المستقرة دون تكرار:

1. **تلاوة قالون عن نافع (`QuranQiraatAudioService`):** تشغيل آية بآية من مصدر Quranpedia الموثّق والمدقّق سابقاً في التقرير 23 (`https://files.quranpedia.net/recitations/257/SSSAAA.mp3`) مع تخزين محلي تلقائي (Offline Cache) بعد أول استماع — **ولا يُستبدل بحفص مطلقاً**.
2. **التفسير والإعراب وشجرة النحو والصرف:** عبر `showAyahDetailsSheet` الموجودة في التطبيق.
3. **غريب القرآن والمتشابهات اللفظية:** عبر `showAyahGharibAndMutashabihatSheet` مع دعم الانتقال المباشر إلى الآية المتشابهة داخل قارئ قالون نفسه.
4. **إضافة ملاحظة قرآنية:** عبر `showMushafNoteEditorSheet`.
5. **إضافة/إزالة علامة مرجعية:** عبر `QuranStorageService.toggleBookmark`.
6. **نسخ نص الآية:** عبر `Clipboard.setData`.

### وظائف غير مضافة وأسبابها
- **التسميع الصوتي وتحديد الكلمة بالصوت داخل صورة PDF:** غير متاح هنا لأن صفحات PDF مصورة (`WebP`) بلا إحداثيات كلمات، ولأن محرك التسميع الأصلي خاص بمصحف حفص (ممنوع تعديله).
- **النقر على الآيات الـ17 المفقودة من `ayah_markers`:** تبقى ظاهرة بصرياً في الصفحة الأصلية دون منطقة نقر تخمينية.

---

## 4. الملفات المنشأة والمعدّلة
- **أُنشئت:**
  - `tools/ali_alnahhas_pilot/audit_task29_ayah_markers.py`
  - `tools/ali_alnahhas_pilot/update_task29_ayah_index.py`
  - `lib/quran/widgets/sheets/nahhas_ayah_action_sheet.dart`
- **عُدّلت:**
  - `assets/quran/nahhas_qaloon_page_index.json.gz` (تحديث الفهرس فقط بإضافة `6,219` `ayah_hitboxes` — الحجم `119.5 KB`، **دون أي تعديل لصور WebP الـ605 أو ملف PDF**).
  - `lib/quran/models/quran_nahhas_page_models.dart`
  - `lib/quran/widgets/reader/nahhas_original_page_view.dart`
  - `lib/quran/screens/nahhas_mushaf_reader_screen.dart`
  - `test/quran_section3_nahhas_qaloon_test.dart`

---

## 5. نتائج الاختبارات والتحقق الحي (Galaxy S24 Ultra)

| الفحص | النتيجة |
|---|---|
| الحوكمة (`lib/quran/`) | **`OVER_500 = 0`, `PART = 0`** ✅ |
| `flutter analyze lib/quran test/quran_section3_nahhas_qaloon_test.dart` | **`No issues found!`** ✅ |
| الاختبارات الآلية (القسم 3 + عدم التأثير على القسمين 1 و2) | **`41 / 41 All tests passed!`** ✅ |
| حجم Debug APK بعد التعديل | **`407,029,820 B`** (زيادة `124 KB` فقط للفهرس والواجهة، `Performing Streamed Install: Success`) ✅ |
| التحقق الحي على Samsung Galaxy S24 Ultra | مطابقة الدوائر التفاعلية بدقة على أرقام الآيات (`٣٨..٤٨` في صفحة 8) وفتح بطاقة `سورة البقرة • الآية ٤١` من أول نقرة دون تداخل مع الهوامش ✅ |

### لقطات الشاشة الحية
- شارات أرقام الآيات التفاعلية فوق الصفحة الأصلية (صفحة 8): [t29_1_ayah_hitboxes.png](file:///C:/Users/ASUS/.gemini/antigravity/brain/28593f5f-cd7e-4a79-9f90-3829ce95cd10/t29_1_ayah_hitboxes.png)
- بطاقة إجراءات الآية بعد النقر على `٤١` (`تلاوة قالون` + `التفسير والإعراب` + `غريب ومتشابهات` + `ملاحظة` + `علامة مرجعية` + `نسخ`): [t29_2_ayah_action_sheet.png](file:///C:/Users/ASUS/.gemini/antigravity/brain/28593f5f-cd7e-4a79-9f90-3829ce95cd10/t29_2_ayah_action_sheet.png)

---

## 6. المشكلات المتبقية بوضوح
1. 17 آية فقط (0.27%) بلا شارة نقر بسبب عدم استخراجها بترتيب سليم في `m1_extracted.json` (يمكن إضافتها يدوياً مستقبلاً دون تخمين).
2. تلاوة قالون (`rec/257`) تحتاج إنترنت في **أول تشغيل لكل آية فقط** ثم تُحفظ محلياً (Offline Cache) وتعمل بعدها دون إنترنت.
3. التفاعل مقتصر على **رقم الآية** و**الهوامش الجانبية والسفلية**، وليس على كامل سطر نص الآية لعدم وجود `Text Bounding Boxes` في المصدر.
