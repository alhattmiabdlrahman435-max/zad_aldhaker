# Task 30 — 100% Digital Interactive Qira'at Mushaf Pages (Section 3 — Qaloon)

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)  
**Branch:** `phase1-ui-redesign`  
**Date:** 2026-12-18  
**Device Installed:** Samsung Galaxy S24 Ultra (`SM_S928B`, ADB `R5CWC4KJJ2F`)  
**Scope:** Convert Section 3's Qaloon Mushaf reader from 74.10 MB static WebP images to **100% digital, word-and-letter-interactive Mushaf pages (604 official Madani pages)** matching Sheikh Ali Al-Nahhas's exact 2-column layout, with an extensible programmatic Usool/Farsh rule engine and zero edits to Sections 1 or 2.

---

## 1. الإجابة على سؤالك الاستراتيجي
> **«هل نستطيع تنفيذ نفس هذه الخدمة بدون مصحف علي النحاس (نسخة رقمية بالكامل وتفاعلية على مستوى كل كلمة وحرف مثل القسمين الأولين)؟»**

**نعم — وهذا بالضبط ما تم تنفيذه الآن!**
- المعمارية الجديدة لا تعتمد على صور PDF/WebP إطلاقاً، بل تعتمد على **النص القرآني الرقمي الرسمي (Unicode من مجمع الملك فهد)** + **خط الرواية الرسمي (`Qaloon.ttf`)** + **محرك تلوين الأصول البرمجي (`QiraatUsoolHighlighter`)** + **جدول الهوامش الفرشية**.
- وبنفس البنية تماماً يمكن إضافة بقية الروايات المفتوحة من مجمع الملك فهد (**ورش، شعبة، الدوري، السوسي، البزي، قنبل**) بتعريف `QiraatUsoolRuleSet` لكل رواية (مثلاً: قواعد ورش للتقليل والإبدال والنقل وتغليظ اللام وترقيق الراء ومد البدل) دون أي صور PDF!

---

## 2. ما تم بناؤه في المهمة 30

### أ. محرك تلوين الأصول والفرش القابل للتوسع (`lib/quran/services/qiraat_usool_highlighter.dart`)
- واجهة معمارية مجردة `QiraatUsoolRuleSet` مع تطبيق كامل لقالون (`QaloonUsoolRuleSet`) يعمل على النص الرسمي Unicode وينتج `List<InlineSpan>` تفاعلية على مستوى **الحرف والكلمة**:
  1. **الأحمر (`#DC0000` / ليلي `#FF5C5C`) — الحرف المختلف (الفرش):** الكلمات المرتبطة بهوامش الخلاف في الآية.
  2. **البنفسجي (`#7030A0` / ليلي `#C084FC`) — ميم الجمع:** تلوين حرف الميم الأخير وحركته فقط (مثل: `عَلَيْهِمْ`, `رَزَقْنَاهُمْ`, `لَكُمْ`, `هُمْ`) مع استثناء الأسماء المفردة (`حَكِيمٌ`, `عَلِيمٌ`, `إِبْرَاهِيمَ`, `جَهَنَّمَ`, `اللَّهُمَّ`...).
  3. **البرتقالي (`#E36C0A` / ليلي `#FB923C`) — الغنة في اللام والراء من الطيبة:** التنوين أو النون الساكنة المتبوعة بـ `ل` أو `ر` في بداية الكلمة التالية (تلوين موضع الإدغام فقط مع الحفاظ على تلوين ميم الجمع في بقية الكلمة).
  4. **الأخضر (`#009944` / ليلي `#34D399`) — مد التعظيم وزيادات الطيبة:** مواضع `لا إله إلا` + نصوص زيادات الطيبة في الهامش.

### ب. واجهة الصفحة الرقمية المطابقة لتنسيق مصحف علي النحاس (604 صفحات)
- **`lib/quran/widgets/reader/digital_qiraat_legend_bar.dart`:** شريط دليل الألوان العلوي (4 كبسولات تفاعلية قابلة للضغط لإظهار/إخفاء كل فئة لونية ديناميكياً) + مربع الحواشي السفلية `DigitalQiraatFootnotesBox`.
- **`lib/quran/widgets/reader/digital_qiraat_page_view.dart`:** جدول السورة بعمودين داخل إطار المصحف المزدوج (برأس أزرق فاتح `#B9CAE6` نهاراً و`#22324A` ليلاً):
  - **العمود الأيمن (~31% — الهامش):** اسم السورة + بطاقات الهوامش (رقم الآية + `﴿ الكلمة ﴾` بالأحمر + شرح الشاطبية + زيادة الطيبة بالأخضر).
  - **العمود الأيسر (~69% — متن المصحف):** عنوان السورة المزخرف + البسملة + نص الآيات متصلاً بخط `Qaloon.ttf` مع فواصل أرقام الآيات `﴿١﴾`.
  - دعم كامل لـ **تكبير/تصغير الخط (`أ+`/`أ-`)** و**الوضع الليلي/النهاري (`🌙`/`☀️`)** و**التنقل بين الـ604 صفحات** (مع الجزء وفهرس الـ114 سورة والانتقال برقم الصفحة أو الآية).

### ج. التفاعل الكامل على مستوى كل كلمة وكل آية
- **النقر على كلمة ملوّنة بالأحمر (فرش):** يُبرز بطاقة هامشها في العمود الأيمن فوراً بالخلفية الذهبية (`#FFF3B0` / ليلي `#4B3D0B`) ويفتح `showNahhasMarginNoteSheet` ببيان حالة التحقق العلمي الصريح.
- **النقر على أي بطاقة هامش في العمود الأيمن:** يُبرز كلمتها في المتن ويفتح تفاصيلها.
- **النقر على أي كلمة عادية أو على رقم الآية `﴿n﴾`:** يفتح `showNahhasAyahActionSheet` بنفس الوظائف المربوطة: تلاوة قالون (`rec/257`)، التفسير والإعراب (`showAyahDetailsSheet`)، الغريب والمتشابهات (`showAyahGharibAndMutashabihatSheet`)، إضافة ملاحظة، العلامة المرجعية، ونسخ الآية.

---

## 3. تقليل حجم التطبيق (إزالة صور WebP الـ74 ميجابايت)

| النسخة | أصول مصحف قالون | حجم Debug APK | الفرق الصافي |
|---|---|---:|---:|
| **Task 29 (605 صور WebP)** | `74.10 MB` (WebP) + `119 KB` + `435 KB` | `407,029,820 B` (`388.17 MB`) | — |
| **Task 30 (604 صفحات رقمية 100%)** | `322 KB` (`nahhas_qaloon_digital_pages.json.gz`) + `435 KB` | **`339,714,439 B` (`323.98 MB`)** | **توفير `67.32 MB` (`64.19 MiB`)!** |

---

## 4. الملفات المنشأة والمعدّلة
- **أُنشئت:**
  - `tools/ali_alnahhas_pilot/build_task30_digital_pages.py`
  - `assets/quran/nahhas_qaloon_digital_pages.json.gz` (`322,259 B`, 604 صفحات رسمية)
  - `lib/quran/models/quran_digital_qiraat_models.dart`
  - `lib/quran/services/qiraat_usool_highlighter.dart`
  - `lib/quran/widgets/reader/digital_qiraat_legend_bar.dart`
  - `lib/quran/widgets/reader/digital_qiraat_page_view.dart`
- **عُدّلت:**
  - `lib/quran/services/quran_nahhas_mushaf_store.dart` (إضافة `loadDigitalPages` وحفظ آخر صفحة رقمية)
  - `lib/quran/widgets/sheets/nahhas_page_navigation_sheet.dart` (التنقل بين 604 صفحات و114 سورة)
  - `lib/quran/screens/nahhas_mushaf_reader_screen.dart` (العرض الرقمي التفاعلي كوضع افتراضي + أزرار الوضع الليلي وحجم الخط)
  - `pubspec.yaml` (إزالة مجلد صور WebP)
  - `test/quran_section3_nahhas_qaloon_test.dart`
- **حُذفت (تخفيف الحجم):**
  - `assets/quran/nahhas_qaloon_pages/` (605 صور WebP بحجم 74.10 MB)
  - `assets/quran/nahhas_qaloon_page_index.json.gz`

> **القسم الأول والقسم الثاني ومحرك التتبع الصوتي لحفص: لم تُمسّ نهائياً.**

---

## 5. نتائج الاختبارات والتحقق

| الفحص | النتيجة الفعلية |
|---|---|
| الحوكمة (`lib/quran/`) | **`OVER_500 = 0`, `PART = 0`** ✅ |
| `flutter analyze lib/quran test/quran_section3_nahhas_qaloon_test.dart` | **`No issues found!`** ✅ |
| اختبارات القسم 3 (بما فيها محرك الأصول والفرش + 604 صفحات + الواجهة) + عدم التأثير على القسمين 1 و2 | **`40 / 40 All tests passed!`** ✅ |
| بناء وتثبيت Debug APK المخفّف على Galaxy S24 Ultra | **`339,714,439 B` (`-67.32 MB`) — `Performing Streamed Install: Success`** ✅ |

> **ملاحظة حول لقطات الشاشة الحية:** تم تثبيت النسخة الجديدة بنجاح على Galaxy S24 Ultra، ولم نلتقط لقطات شاشة آلية لأنك كنت تستخدم تطبيقات أخرى على الهاتف في تلك اللحظة حفاظاً على خصوصيتك؛ النسخة جاهزة الآن للفتح والتجربة المباشرة على هاتفك.
