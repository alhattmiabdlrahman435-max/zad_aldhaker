# 08 — ربط أدوات القرآن وتوحيد تجربة الاستخدام

**المشروع:** زاد الذاكر (`E:\zad_aldhaker`)  
**التاريخ:** 2026-12-17

---

## 1. ربط أدوات التطبيق بالرواية النشطة

عند النقر على أي آية (عبر مضلعها الدقيق `ayahPolygon` على صفحة SVG أو عبر النص في العرض النصي)، يظهر شريط الآية الموحد [mushaf_riwayah_ayah_bar.dart](file:///E:/zad_aldhaker/lib/quran/widgets/reader/mushaf_riwayah_ayah_bar.dart) ويوفر:

| الأداة | آلية الربط بالرواية | مراعاة اختلاف العدّ (`number_in_hafs`) |
|---|---|---|
| **التفسير** | يفتح `AyahDetailsSheet(tab: 0)` | يربط عبر `ayah.primaryHafsAyah` ويعرض تنبيه «تقابل في حفص: آية X» عند اختلاف العدّ |
| **الإعراب والصرف وشجرة النحو** | يفتح `AyahDetailsSheet(tab: 2)` | يربط عبر `ayah.primaryHafsAyah` |
| **غريب القرآن والمتشابهات** | يفتح `showAyahGharibAndMutashabihatSheet` | يربط عبر `ayah.primaryHafsAyah` ويعود عند النقر على الآية المتشابهة إلى الموضع المقابل في الرواية عبر `findAyah(..., matchHafsNumber: true)` |
| **القراءات العشر** | يفتح `showMushafQiraatSheet` | يعرض مواضع الخلاف للآية مع إمكانية مقارنة جميع الرواة العشرين |
| **العلامات المرجعية** | زر `Bookmark` داخل شريط الآية + تظليل الآية المعلمة على صفحة SVG | يحفظ السورة ورقم الآية والصفحة واسم السورة |
| **الملاحظات الشخصية** | زر «ملاحظة» يفتح `showMushafNoteEditorSheet` | يربط الملاحظة بالآية عبر `primaryHafsAyah` |
| **التسميع والمراجعة** | زر الميكروفون في الشريط العلوي (`RiwayahStatusBanner`) | يعمل مباشرة على صفحة الرواية ويحفظ النتائج تحت `riwayahId = meta.mushafId` |
| **العودة إلى حفص** | زر «حفص» بضغطة واحدة في الشريط العلوي | يوقف صوت الرواية ويستعيد مصحف حفص على نفس الصفحة فوراً |

---

## 2. توحيد سلوك تبديل الرواية

عند تبديل الرواية من [mushaf_riwayah_picker_sheet.dart](file:///E:/zad_aldhaker/lib/quran/widgets/sheets/mushaf_riwayah_picker_sheet.dart):
1. إيقاف أي صوت سابق (`QuranRiwayahAudioService.instance.stop()` و`stopHafsVoiceIfActive()`).
2. تحديث بيانات المصحف ومصدر الصفحة (SVG أو نص عثماني مضبوط).
3. تصفير التحديد والتكبير وحفظ الاختيار في `SharedPreferences` لاستعادته بعد إعادة التشغيل.
