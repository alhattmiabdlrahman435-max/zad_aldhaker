# Zad Al-Dhaker — Wahy-Inspired Quran Content Redesign & Tafsir Pipeline Fix Report

**Project:** `E:\zad_aldhaker`  
**Branch:** `phase1-ui-redesign`  
**Date:** 2026-12-17  

---

## 1. نتائج دراسة تطبيق «وحي» (`com.logicdev.quran_reader`)

تم فحص واجهات تطبيق «وحي» مباشرة على الهاتف المتصل (`R5CWC4KJJ2F`) عبر تحليل بنية العرض (`uiautomator dump`) دون نقل أي أصول أو شفرة:

- **بنية عرض التفسير والإعراب:**
  - شريط آية تفاعلي في أعلى النافذة حيث تكون **كل كلمة قابلة للنقر منفردةً** لفتح تحليلها دون الخروج من السياق.
  - عرض مركّز وواضح لاسم الكتاب والمؤلف مع نص مريح للقراءة الطويلة دون إغراق الشاشة بتكديس عدة تفاسير طويلة افتراضياً.
  - شريط تنقل سفلي ثابت بين الآيات (`السابقة` | `اسم السورة : رقم الآية` | `التالية`) يتيح تصفح التفسير والإعراب للآيات المتتالية دون إغلاق النافذة.
- **مكتبة التفاسير في «وحي»:**
  - فصل واضح بين تبويب **`الكتب المثبتة`** وتبويب **`التحميل`** (لتجنب اختلاط الكتب المحمّلة بكتب المتجر/التنزيل).
  - عرض نبذة علمية واضحة عن كل كتاب ومؤلفه.

---

## 2. مقارنة الواجهات السابقة والمطوّرة

| العنصر | قبل التطوير | بعد التطوير (مستوحى من وحي + تحسينات زاد الذاكر) |
|---|---|---|
| نص الآية أعلى نافذة التفسير | نص ثابت غير تفاعلي | **`AyahInteractiveWordBox`:** كل كلمة قابلة للنقر لفتح بطاقة الكلمة (الصرف/الإعراب/التجويد/الجذر) |
| الانتقال بين الآيات | يتطلب إغلاق النافذة والنقر على آية أخرى | **`AyahBottomStepperBar`:** شريط سفلي للتنقل المباشر (`السابقة` / `التالية`) مع تحديث فوري للتفسير وشجرة الإعراب |
| عرض التفاسير المحمّلة | تكديس `الكل` يخفي التفاسير المحمّلة أسفل السعدي، دون `didUpdateWidget`، وإخفاء صامت عند غياب النص | تحديث تلقائي عند تغيير الآية + تركيز تلقائي على التفسير النشط/المحمّل حديثاً + وضع **`مقارنة`** + شريط تقدم ورسالة واضحة للآيات غير المشمولة |
| مدير التفاسير | قائمة واحدة مختلطة | 3 تبويبات واضحة: **`المثبتة (N)`** | **`التحميل (M)`** (بتصنيفات + تنزيل جماعي) | **`بحث`** |
| الإعراب والصرف والنحو | تبويب منفصل | تبويب **`الإعراب`** بشجرة علاقات نحوية تفاعلية (`NoorBayan EQTB` — `MIT`) + زر **`شجرة الإعراب`** المباشر داخل سياق التفسير |

---

## 3. السبب الجذري لعدم ظهور التفاسير المحمّلة

أظهر الفحص المباشر لقاعدة البيانات `ramadan_local.db` ومجلد `app_flutter/quran_packs/` وسجلات `logcat` على الهاتف (`R5CWC4KJJ2F`) **أربعة أسباب جذرية متكاملة**:

1. **فشل التنزيل عند السورة 112 بسبب `HTTP 403` من `cdn.jsdelivr.net`:**
   - سجل الهاتف الفعلي: `Tafsir download failed (ar-tafsir-ibn-kathir): HttpException: HTTP 403 for https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/ar-tafsir-ibn-kathir/112.json`.
   - بسبب إرسال 114 طلباً متتالياً دون `User-Agent` ودون إعادة محاولة أو مرآة احتياطية، كان التنزيل يصل إلى **98%** ثم يُلغى دون حفظ الملف.
2. **صيغة JSON (`List` و`Map`):** كان استخراج البيانات سابقاً يتجاهل صيغة `List` (المستخدمة في 14 إصداراً من `spa5k`) وصيغة `Map` (المستخدمة في `meibassam/Quran-Data-JSON`).
3. **غياب `didUpdateWidget` والإخفاء الصامت في `DynamicTafsirPacksSection`:** عند تغيير الآية لا يُعاد تحميل نص التفسير المحمّل، وإذا كانت الآية غير موجودة في حزمة تراثية جزئية كان يُخفى التفسير بصمت دون أي تنبيه.
4. **فك ضغط الحزم الكبيرة على خيط الواجهة:** كان فك ضغط ملفات مثل ابن كثير والرازي يعمل بشكل متزامن على الخيط الرئيسي.

---

## 4. طريقة الإصلاح المنفّذة

- إنشاء [quran_tafsir_pack_fetcher.dart](file:///e:/zad_aldhaker/lib/quran/services/quran_tafsir_pack_fetcher.dart):
  - إضافة `User-Agent` مخصص + إعادة محاولة مع انتظار قصير + **مرآة احتياطية تلقائية** (`cdn.jsdelivr.net` ← `raw.githubusercontent.com`) لكل سورة.
  - دعم جميع صيغ JSON (`List` و`Map<String, String>` و`Map.ayahs`) وتنظيف وسوم HTML إن وُجدت دون تعديل النص العربي.
- تحديث [quran_tafsir_manager_service.dart](file:///e:/zad_aldhaker/lib/quran/services/quran_tafsir_manager_service.dart):
  - ضغط وفك ضغط الحزم عبر `compute(...)` في خلفية معزولة (`Isolate`).
  - تفعيل تلقائي لـ `activePackIdNotifier` عند اكتمال تنزيل أي تفسير ليعرضه مباشرة عند فتح الآيات.
  - تنظيف الصف القديم غير المثبت `arabic_mokhtasar`.
- تحديث [dynamic_tafsir_packs_section.dart](file:///e:/zad_aldhaker/lib/quran/widgets/scholarly/dynamic_tafsir_packs_section.dart) و[ayah_details_sheet.dart](file:///e:/zad_aldhaker/lib/quran/widgets/scholarly/ayah_details_sheet.dart) و[ayah_interactive_header.dart](file:///e:/zad_aldhaker/lib/quran/widgets/scholarly/ayah_interactive_header.dart) و[mushaf_tafsir_manager_sheet.dart](file:///e:/zad_aldhaker/lib/quran/widgets/sheets/mushaf_tafsir_manager_sheet.dart).

---

## 5. التفاسير المختبرة ونتائج Offline وإعادة التشغيل

- **الاختبار البرمجي الشامل (E2E + Offline + Restart):**
  - تم اختبار **تفسير ابن كثير (`ar-tafsir-ibn-kathir`)** و**مفاتيح الغيب للرازي (`tafsir-al-razi`)** بملفات `.json.gz` محلية، ثم مسح جميع الكاشات في الذاكرة (`resetCacheForTest()`) لمحاكاة إعادة تشغيل التطبيق دون إنترنت، وتم التحقق من استرجاع النصوص المطابقة لآيات من الفاتحة (`1:1`) والبقرة (`2:255`) والإخلاص (`112:1`).
- **التحقق المباشر على الهاتف الفعلي (`R5CWC4KJJ2F`):**
  - التحقق من وجود الملف المحمّل محلياً (`tafsir_ar-tafsir-al-mukhtasar.json.gz`، `530,832` بايت، `6,236` آية) وحالته في `ramadan_local.db` (`is_installed=1, is_enabled=1`).
  - فتح سورة البقرة الآية `2` ثم الانتقال بزر `التالية` إلى الآية `3` داخل التطبيق الفعلي والتحقق عبر `uiautomator dump` من ظهور نص **«المختصر في تفسير القرآن الكريم»** المحمّل فعلياً داخل الواجهة، وظهور شريط الكلمات التفاعلي وشريط التنقل السفلي.

---

## 6. الملفات المعدّلة والمضافة

- **جديد:** `lib/quran/services/quran_tafsir_pack_fetcher.dart` (105 أسطر)
- **جديد:** `lib/quran/widgets/scholarly/ayah_interactive_header.dart` (167 سطراً)
- **معدّل:** `lib/quran/services/quran_tafsir_manager_service.dart` (410 أسطر)
- **معدّل:** `lib/quran/widgets/scholarly/dynamic_tafsir_packs_section.dart` (301 سطراً)
- **معدّل:** `lib/quran/widgets/scholarly/ayah_details_sheet.dart` (491 سطراً)
- **معدّل:** `lib/quran/widgets/scholarly/ayah_irab_tab.dart` (194 سطراً)
- **معدّل:** `lib/quran/widgets/sheets/mushaf_tafsir_manager_sheet.dart` (483 سطراً)
- **معدّل:** `test/quran_phase3_features_test.dart`

---

## 7. نتائج التحليل الساكن والاختبارات وبناء APK

- **`flutter analyze`:** `No issues found!`
- **حوكمة الملفات في `lib/quran/`:** `OVER_500 = 0`، `PART_COUNT = 0`، `Firebase = 0`، ومحرك تتبع التلاوة لم يُعدّل.
- **الاختبارات الآلية:** **`76 / 76` اختباراً ناجحاً** (`75/75` حزمة اختبارات القرآن والتوافق + `1/1` `Ayah scholarly sheet`).
- **بناء APK والتثبيت على الهاتف (`R5CWC4KJJ2F`):** ناجح ومثبّت ويعمل فعلياً على الجهاز.
