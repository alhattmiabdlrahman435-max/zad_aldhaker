# Task 27 — Integrate Qaloon Mushaf into Section 3: Ali Al-Nahhas Mushafs

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)  
**Branch:** `phase1-ui-redesign`  
**Date:** 2026-12-18  
**Device Verified:** Samsung Galaxy S24 Ultra (`SM_S928B`, ADB `R5CWC4KJJ2F`, 1440×3120)  
**Scope:** Production integration of **مصحف قالون من الشاطبية والطيبة** only as the first available Mushaf inside an independent Section 3 (**مصاحف الشيخ علي النحاس**), without modifying Sections 1 or 2.

---

## 1. حالة القسم الثالث قبل التنفيذ
- لم تكن توجد أي واجهة أو نماذج بيانات أو خدمات أو أصول خاصة بقسم **مصاحف الشيخ علي النحاس** داخل `lib/quran/` أو `assets/quran/`.
- كان القسم موجوداً فقط كتجربة معزولة في Task 26 (`tools/ali_alnahhas_pilot/` + `test/pilots/`).

---

## 2. الملفات التي أُنشئت
1. **الأصول (Offline Assets):**
   - `assets/quran/nahhas_qaloon_shatibiyyah_tayyibah.json.gz` — نسخة مضغوطة (GZip level 9، الحجم: **`435,005 B` / ~425 KB** بدلاً من `4.84 MB` خام) من مخرجات Task 26 (`114` سورة، `6,214` آية، `1,555` هامشاً). **لم يُنسخ أي ملف PDF.**
   - `assets/fonts/Qaloon.ttf` — خط رواية قالون الرسمي من مجمع الملك فهد (`260,592 B`، ترويسة TrueType سليمة `00010000`).
2. **نماذج البيانات والخدمة:**
   - `lib/quran/models/quran_nahhas_mushaf_models.dart` — نماذج القسم الثالث (`NahhasMushafCatalogEntry`, `NahhasVerificationStatus`, `NahhasMushafSurah`, `NahhasMushafAyah`, `NahhasMarginNote`, `NahhasMushafData`).
   - `lib/quran/services/quran_nahhas_mushaf_store.dart` — مخزن محلي كسول (`Lazy Singleton`) يفك ضغط JSON عند الطلب فقط، ويخزنه في الذاكرة، ويحفظ آخر سورة مقروءة عبر `SharedPreferences`.
3. **الواجهات (مستقلة تماماً عن القسمين 1 و2):**
   - `lib/quran/screens/nahhas_mushafs_library_screen.dart` — شاشة مكتبة القسم الثالث (`مصاحف الشيخ علي النحاس`) + بطاقة الدخول `NahhasSectionEntryCard`. تعرض **مصحف قالون فقط** دون أي مصاحف وهمية.
   - `lib/quran/screens/nahhas_mushaf_reader_screen.dart` — شاشة قراءة مصحف قالون (شريط السورة، فهرس السور القابل للبحث، إعدادات حجم الخط والهوامش، والتنقل بين السور).
   - `lib/quran/widgets/reader/nahhas_mushaf_surah_body.dart` — عرض النص القرآني الرسمي بخط `QaloonNahhas` باتجاه RTL، وتمييز الكلمات المربوطة بالهوامش، وقسم الملاحظات العامة المنفصل.
   - `lib/quran/widgets/sheets/nahhas_margin_note_sheet.dart` — بطاقة تفاصيل الهامش (الشاطبية + زيادة الطيبة بالأخضر + اللون الدلالي + شريط حالة التحقق الصريح) + نافذة اختيار السورة.
4. **الاختبارات:**
   - `test/quran_section3_nahhas_qaloon_test.dart` — اختبارات سلامة البيانات الـ114 سورة / 6,214 آية / 1,555 هامشاً + اختبارات الخط وRTL والتنقل والهوامش وحماية غير المراجع.

---

## 3. الملفات التي عُدّلت (تعديلات جراحية محدودة فقط)
1. `pubspec.yaml` — تسجيل الخط `family: QaloonNahhas` → `assets/fonts/Qaloon.ttf` فقط (مجلد `assets/quran/` مسجّل مسبقاً؛ ولم تُضف أي حزم خارجية).
2. `lib/quran/screens/quran_hub_screen.dart` — إضافة بطاقة الدخول `NahhasSectionEntryCard` أسفل بطاقة استئناف القراءة (بقي الملف تحت 500 سطر).
3. `lib/quran/widgets/navigation/mushaf_tools_sidebar.dart` — إضافة بند «مصاحف الشيخ علي النحاس (قالون)» في القائمة الجانبية للمصحف.

> **لم يُعدّل أي ملف من القسم الأول أو القسم الثاني أو `mushaf_reader_screen.dart` أو محرك التتبع الصوتي أو حزمة `Qaloon_Delivery` الأصلية.**

---

## 4. معمارية القسم الثالث
- **استقلال معماري كامل:** حزمة مستقلة (Models → Lazy Store → Library Screen → Reader Screen + Surah Body + Margin Sheet) لا تشارك حالة مع `QuranRiwayahMushafStore` (القسم 1) ولا `QuranQiraatStore` (القسم 2).
- **قابلة للتوسع مستقبلاً:** `NahhasMushafCatalogEntry.availableMushafs` يدعم إضافة مصاحف أخرى لاحقاً (مع اختلاف الخط والرواية والطريق والعدّ) دون تعديل شاشات العرض، لكنه يعرض حالياً **مصحف قالون وحده**.
- **الالتزام بحوكمة المشروع:** جميع ملفات `lib/quran/` أقل من 500 سطر (`OVER_500 = 0`)، و`PART = 0`، و`Firebase = 0`.

---

## 5. طريقة تحميل بيانات قالون والخط
- **البيانات:** مضغوطة في `assets/quran/nahhas_qaloon_shatibiyyah_tayyibah.json.gz` (~425 KB). لا تُحمّل عند تشغيل التطبيق؛ تُحمّل وتُفك وتُفهرس مرة واحدة فقط عند فتح مصحف قالون عبر `QuranNahhasMushafStore.instance.loadMushaf(...)` ثم تُحفظ في الذاكرة.
- **الخط:** مُضمّن محلياً في `assets/fonts/Qaloon.ttf` ومسجّل باسم `QaloonNahhas` في `pubspec.yaml` — يعمل 100% دون إنترنت.

---

## 6. طريقة عرض الهوامش والتعامل مع البيانات غير المراجعة
- **الوضع الافتراضي الآمن:** يعرض فقط الهوامش المطابَقة حرفياً (`AUTO_MATCHED` exact: `992` هامشاً) أو المعتمدة بشرياً (`HUMAN_VERIFIED`: `0` حالياً)، مع **شريط توضيح صريح** في أعلى الصفحة وداخل كل بطاقة هامش:
  > **«مطابقة آلية حرفية — بانتظار المراجعة العلمية»**
- **الهوامش التقريبية وغير المراجعة (`204` fuzzy + `245` `NEEDS_REVIEW`):** **مخفية افتراضياً** ولا تُعرض إلا إذا فعّل المستخدم يدوياً خيار «إظهار الهوامش التقريبية وغير المراجعة» من إعدادات القارئ، وتظهر بوسم صريح `(غير مراجع)` وخط منقط وتنبيه برتقالي.
- **الملاحظات العامة (`114` `GENERAL_NOTE`):** مفصولة تماماً في بطاقة مستقلة أسفل السورة (`ملاحظات عامة في السورة — غير مرتبطة بآية محددة`).
- **الألوان الدلالية للهوامش:** مفعّلة بالكامل (`#00b050` زيادة الطيبة، `#ff0000` الحرف المختلف، `#7030a0` صلة ميم الجمع، `#e36c0a` الغنة في اللام والراء).
- **تلوين المتن (6,707 موضع في PDF):** **لم يُعرض ولم يُخمّن** التزاماً بقيد عدم استخدام إحداثيات PDF غير المربوطة بالنص الرسمي.

---

## 7. نتائج الاختبارات والتحقق

| الفحص | النتيجة الفعلية |
|---|---|
| الحوكمة (`lib/quran/`) | **`OVER_500 = 0`, `PART = 0`** ✅ |
| `flutter analyze lib/quran test/quran_section3_nahhas_qaloon_test.dart` | **`No issues found!`** ✅ |
| اختبارات القسم الثالث + اختبارات عدم التأثير على القسمين 1 و2 (6 ملفات اختبار) | **`40 / 40 All tests passed!`** ✅ |
| بناء Debug APK وتثبيته على Galaxy S24 Ultra | **`app-debug.apk` (`339,655,178 B`, 42.6s) — `Performing Streamed Install: Success`** ✅ |

---

## 8. لقطات الشاشة الحية من Samsung Galaxy S24 Ultra
1. **مدخل القسم الثالث داخل شاشة القرآن الكريم:** [t27_1_entry.png](file:///C:/Users/ASUS/.gemini/antigravity/brain/28593f5f-cd7e-4a79-9f90-3829ce95cd10/t27_1_entry.png)
2. **شاشة مكتبة مصاحف الشيخ علي النحاس (مصحف قالون وحده):** [t27_3_baqarah_reader.png](file:///C:/Users/ASUS/.gemini/antigravity/brain/28593f5f-cd7e-4a79-9f90-3829ce95cd10/t27_3_baqarah_reader.png)
3. **شاشة قراءة مصحف قالون (سورة آل عمران — خط قالون الرسمي + الكلمات المربوطة + شريط التوضيح):** [t27_4_qaloon_reader.png](file:///C:/Users/ASUS/.gemini/antigravity/brain/28593f5f-cd7e-4a79-9f90-3829ce95cd10/t27_4_qaloon_reader.png)
4. **بطاقة تفاصيل الهامش (`وَأَنزَلَ الْفُرْقَانَ` — الشاطبية + رقم PDF + حالة المطابقة الصريحة):** [t27_5_margin_sheet.png](file:///C:/Users/ASUS/.gemini/antigravity/brain/28593f5f-cd7e-4a79-9f90-3829ce95cd10/t27_5_margin_sheet.png)
5. **سورة البقرة وإعدادات العرض والهوامش (خيار غير المراجع مغلق افتراضياً):** [t27_2_library.png](file:///C:/Users/ASUS/.gemini/antigravity/brain/28593f5f-cd7e-4a79-9f90-3829ce95cd10/t27_2_library.png)

---

## 9. ما أصبح متاحاً للمستخدم فعلياً vs ما بقي خارج النطاق حالياً

### متاح ومختبر فعلياً على الهاتف (دون إنترنت)
- الدخول إلى قسم **«مصاحف الشيخ علي النحاس»** من شاشة القرآن الكريم أو القائمة الجانبية للمصحف.
- فتح **«مصحف قالون من الشاطبية والطيبة»** وقراءة السور الـ114 والآيات الـ6,214 (العدّ المدني) بخط قالون العثماني الرسمي.
- التنقل بين السور (السابقة/التالية + فهرس السور القابل للبحث) وحفظ آخر سورة مقروءة.
- استعراض الهوامش المربوطة بالكلمات والآيات بألوانها الدلالية (الشاطبية + زيادة الطيبة) مع بيان صريح لحالة التحقق، وفصل الملاحظات العامة.
- التحكم بحجم الخط وبإظهار/إخفاء الهوامش التقريبية وغير المراجعة.

### المشكلات المتبقية / غير المنفذة حالياً (وفق القيود)
- **المراجعة البشرية العلمية:** لا تزال `0 / 1,555` هامشاً (بانتظار مراجعة متخصص باستخدام أداة المراجعة المعزولة من Task 26).
- **تلوين كلمات المتن الـ6,707:** غير مربوطة بعد بكلمات النص الرسمي، لذا لم تُعرض تخميناً.
- **بقية مصاحف الشيخ علي النحاس:** لم يُحوّل أو يُدمج أي مصحف آخر بانتظار مراجعتك وقرارك.
