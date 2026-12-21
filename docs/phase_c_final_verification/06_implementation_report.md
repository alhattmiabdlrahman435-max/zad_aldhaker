# 06 — تقرير التنفيذ البرمجي (Gate 3)
**المشروع:** زاد الذاكر (`E:\zad_aldhaker`) — الفرع: `phase1-ui-redesign`  
**تاريخ الإنجاز:** 2026-12-17

---

## 1. الملفات المعدَّلة والمضافة

| الملف | النوع | الأسطر | التغييرات المنفَّذة |
|---|---|---|---|
| `lib/quran/models/quran_tafsir_pack_models.dart` | معدَّل | 268 | إضافة `directDumpUrl` و`expectedUniqueBlocks` إلى `QuranTafsirPack`، وإضافة `TafsirEntryStatus` (`standalone`, `merged`, `notCovered`, `corrupt`) و`QuranTafsirEntry` و`DecodedTafsirPackData` لدعم صيغة `quranpedia_v2` منزوعة التكرار مع التوافق التام مع `v1`. |
| `lib/quran/models/quran_tafsir_catalog.dart` | معدَّل | 480 | ربط الكتب الثلاثة (`309`, `162`, `318`) بروابطها الرسمية المباشرة في `api.quranpedia.net/dumps/` مع تحديث `expectedAyahCount` (`4992`, `4820`, `5911`) و`expectedUniqueBlocks` (`1544`, `4735`, `1343`) والأحجام الحقيقية ورقم الإصدار (`2026-08-10`). |
| `lib/quran/services/quran_tafsir_pack_fetcher.dart` | معدَّل | 392 | إضافة تنزيل أحادي متدفق `fetchQuranpediaDump` مع تقدم فعلي وإلغاء فوري، ومحلل `parseQuranpediaDumpBytes` الذي يحوّل `Global Ayah IDs (1..6236)` الصريحة في `content[i].ayahs` إلى نطاقات محلية داخل السورة (دون أي Regex أو تخمين)، وفاحص السلامة `verifyDecodedPackIntegrity` الذي يميّز بين `uniqueBlockCount` و`coveredAyahCount`. |
| `lib/quran/services/quran_tafsir_search_helper.dart` | جديد | 89 | فصل مساعد البحث النصي الكامل دون إنترنت (`QuranTafsirSearchHelper`) لدعم `v1` و`quranpedia_v2` والمحافظة على حد 500 سطر في الخدمة الرئيسية. |
| `lib/quran/services/quran_tafsir_manager_service.dart` | معدَّل | 465 | دعم التنزيل والتحديث الذري (`atomic rename`) لحزم `quranpedia_v2`، وإضافة `getTafsirEntry()` لكشف الحالات الأربع (`standalone`/`merged`/`notCovered`/`corrupt`) واكتشاف الحزم القديمة `isLegacyFormat`. |
| `lib/quran/widgets/scholarly/classical_irab_books_section.dart` | معدَّل | 466 | التمييز الواضح بين الحالات الست في الواجهة، وعرض شارة التنبيه العلمي الصريح للنصوص المدمجة (`نص مشترك للآيات ...`)، وزر ترقية الحزم المثبتة مسبقاً بصيغة v1، وزر إعادة التنزيل عند تلف الملف. |
| `test/quran_phase_c_classical_irab_test.dart` | معدَّل | 360 | إضافة اختبارات محلل `Quranpedia v2` وتحويل `Global Ayah IDs` وفحص السلامة والبحث دون إنترنت وواجهة النص المدمج. |

---

## 2. التحقق من القيود المعمارية
- عدد ملفات Dart داخل `lib/quran/`: `93` ملفاً.
- ملفات تتجاوز 500 سطر: **`0`**.
- استخدام `part` أو `part of`: **`0`**.
- لم يُستبدل `QAC` أو `EQTB` ولم يُستخدم `MASAQ` ولم يُمس نظام التتبع الصوتي أو `Firebase`.
- لم تُضمَّن أي نصوص كتب إعراب داخل `assets/`.
