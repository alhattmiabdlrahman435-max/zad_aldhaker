# 02 — توفر الكتب وآلية الحصول عليها (Book Availability & Acquisition)

**تاريخ الفحص:** 2026-12-17

| الكتاب | المعرف في التطبيق (`packId`) | الحالة قبل السيناريو C | آلية الحصول في التطبيق | التضمين في APK | العمل Offline |
|---|---|---|---|---|---|
| **التبيان في إعراب القرآن (العكبري)** | `quranpedia-e3rab-309` | موجود بالفعل في `quran_tafsir_catalog.dart` (السطر 417) | تنزيل اختياري عند الطلب عبر `QuranTafsirManagerService` + `QuranTafsirPackFetcher` (`jsDelivr` ← مرآة `GitHub Raw`) | **لا** (حفاظاً على حجم APK وشروط التوزيع) | **نعم** بعد تنزيل المستخدم (`app_flutter/quran_packs/tafsir_quranpedia-e3rab-309.json.gz`) |
| **الدر المصون (السمين الحلبي)** | `al-dur-al-masun-lil-samin-al-halabi` | موجود بالفعل في `quran_tafsir_catalog.dart` (السطر 436) | تنزيل اختياري عند الطلب عبر `QuranTafsirManagerService` | **لا** | **نعم** بعد تنزيل المستخدم |
| **إعراب القرآن (النحاس)** | `quranpedia-e3rab-318` | **مضاف جديد في السيناريو C** (نفس المسار الرسمي `irab/ar/quranpedia-e3rab-318` بعد اجتياز Gate 1) | تنزيل اختياري عند الطلب عبر `QuranTafsirManagerService` | **لا** | **نعم** بعد تنزيل المستخدم |

**النتيجة:** لم تُنشأ أي حزم مكررة؛ أُعيد استخدام تعريفي العكبري والسمين الحلبي القائمين، وأُضيف النحاس (`quranpedia-e3rab-318`) تحت نفس الفئة `TafsirCategory.irabAndSciences` وبنفس مدير الحزم الموحد.
