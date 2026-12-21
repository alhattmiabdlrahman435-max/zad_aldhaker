# 05 — استكمال الحفظ والمراجعة واستقلال بيانات الروايات

**المشروع:** زاد الذاكر (`E:\zad_aldhaker`)  
**التاريخ:** 2026-12-17

---

## 1. الترقية الآمنة لقاعدة البيانات (`SQLite v5 -> v6`)

تمت ترقية [ramadan_database.dart](file:///E:/zad_aldhaker/lib/ramadan/services/ramadan_database.dart) إلى الإصدار `v6` عبر `_migrateQuranRiwayahScopeV6` بأسلوب غير هدّام يحافظ على **100% من بيانات المستخدمين الحالية في رواية حفص** تحت `riwayah_id = 0`:

- إضافة العمود `riwayah_id INTEGER NOT NULL DEFAULT 0` إلى `quran_mistake_history` مع فهرس `idx_qmh_riwayah_ts (riwayah_id, timestamp_ms DESC)`.
- إضافة العمود `riwayah_id INTEGER NOT NULL DEFAULT 0` إلى `quran_srs_cards` مع فهرس `idx_qsc_riwayah_due (riwayah_id, due_at_ms)`.

---

## 2. عزل كامل لبيانات كل رواية

| البيانات | مفتاح حفص (`riwayahId = 0`) | مفتاح الروايات الأخرى (`riwayahId = meta.mushafId`) | الملف |
|---|---|---|---|
| سجل أخطاء التسميع | `riwayah_id = 0` | `riwayah_id = 4, 5, 6, 7, 8, 9, 10` | [quran_hifz_analytics_store.dart](file:///E:/zad_aldhaker/lib/quran/services/quran_hifz_analytics_store.dart) |
| بطاقات التكرار المتباعد (SRS) | `page:<p>` / `ayah:<s>:<a>` | `r<id>:page:<p>` / `r<id>:ayah:<s>:<a>` | [quran_hifz_analytics_store.dart](file:///E:/zad_aldhaker/lib/quran/services/quran_hifz_analytics_store.dart) |
| سجل إتقان الصفحات | `quran_page_mastery_v1` | `quran_page_mastery_r<id>_v1` | [quran_storage_service.dart](file:///E:/zad_aldhaker/lib/quran/services/quran_storage_service.dart) |
| آخر صفحة مقروءة | `lastPage` (حفص) | `quran_riwayah_last_page_<id>` | [quran_storage_service.dart](file:///E:/zad_aldhaker/lib/quran/services/quran_storage_service.dart) |

---

## 3. ربط لوحة الإتقان وسجل الأخطاء

- [mushaf_mastery_and_results_sheet.dart](file:///E:/zad_aldhaker/lib/quran/widgets/sheets/mushaf_mastery_and_results_sheet.dart) و[mushaf_mistake_history_sheet.dart](file:///E:/zad_aldhaker/lib/quran/widgets/sheets/mushaf_mistake_history_sheet.dart) يقرآن تلقائياً `activeMeta?.mushafId ?? 0`، فلا يختلط تقدم حفص بتقدم ورش أو قالون أو غيرها.
- تم إثبات هذا العزل آلياً في اختبار `isolates mistakes, SRS cards, and page mastery across Hafs, Warsh, and Qalun` ضمن [quran_riwayah_svg_and_tasmee_test.dart](file:///E:/zad_aldhaker/test/quran_riwayah_svg_and_tasmee_test.dart) (`PASS`).
