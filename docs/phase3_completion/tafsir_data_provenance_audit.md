# Tafsir Data Provenance — Hardcoded Data Exclusion Audit

**المشروع:** `E:\zad_aldhaker`  
**الفرع:** `phase1-ui-redesign`  
**تاريخ التدقيق:** 2026-12-17  
**الجهاز الفعلي المختبر:** Samsung (`R5CWC4KJJ2F`, Android)  
**نطاق المهمة:** تحقق وتدقيق فقط (لم يُعدَّل أي كود تطبيقي أو بيانات مستخدم).

---

## 1. مسار استرجاع نص التفسير في الكود الإنتاجي والدوال المسؤولة

تم تتبّع المسار الفعلي داخل كود Flutter الإنتاجي من فتح النافذة وحتى رسم النص على الشاشة:

```text
showAyahDetailsSheet()                        [lib/quran/widgets/scholarly/ayah_details_sheet.dart:18, 400]
  └─▶ buildTafsirTab()                        [lib/quran/widgets/scholarly/ayah_details_tabs.dart:11, 26]
        └─▶ DynamicTafsirPacksSection         [lib/quran/widgets/scholarly/dynamic_tafsir_packs_section.dart:13]
              └─▶ _load()                     [dynamic_tafsir_packs_section.dart:86-100]
                    └─▶ QuranTafsirManagerService.instance.getTafsirText(packId, surah, ayah)
                                              [lib/quran/services/quran_tafsir_manager_service.dart:332-342]
                          └─▶ _loadDownloadedMap(packId)
                                              [quran_tafsir_manager_service.dart:344-361]
                                ├─▶ File(pack.filePath!).readAsBytes()        (قراءة محلية من القرص فقط)
                                └─▶ compute(_decodeGzippedPackBytes, bytes)   [quran_tafsir_manager_service.dart:65-72]
                                      └─▶ gzip.decode -> utf8.decode -> jsonDecode -> decoded['map']
                          └─▶ return map?['$surah:$ayah']                     (يُرجع null عند غياب الملف أو الآية)
              └─▶ ScholarCard(body: _extraTexts[pack.packId]!)                [dynamic_tafsir_packs_section.dart:308-318]
                    └─▶ SelectableText(body)                                  [lib/quran/widgets/scholarly/ayah_scholar_cards.dart:157]
```

### الدوال المسؤولة مباشرةً عن قراءة الملف المحلي
1. **`QuranTafsirManagerService._loadDownloadedMap(String packId)`** (`quran_tafsir_manager_service.dart:344-361`):
   - تقرأ مسار الملف المحلي `pack.filePath` من جدول SQLite (`quran_tafsir_packs`).
   - تتحقق من `await file.exists()`؛ وإذا لم يوجد الملف تُرجع `null` مباشرةً.
   - تقرأ البايتات من القرص عبر `await file.readAsBytes()` وتفك ضغطها في Isolate عبر `_decodeGzippedPackBytes`.
   - **لا تستدعي أي `HttpClient` أو شبكة إطلاقاً.**
2. **`QuranTafsirManagerService.getTafsirText(String packId, int surah, int ayah)`** (`quran_tafsir_manager_service.dart:332-342`):
   - لكل التفاسير القابلة للتنزيل (ومنها `tafsir-al-razi` و`tafsir-al-nasafi`) تستدعي `_loadDownloadedMap(packId)` ثم تُرجع `map?['$surah:$ayah']`.
3. **`DynamicTafsirPacksSection.build()`** (`dynamic_tafsir_packs_section.dart:307-329`):
   - إذا كانت القيمة غير `null`: تمررها حرفياً إلى `ScholarCard(body: _extraTexts[pack.packId]!)` -> `SelectableText(body)`.
   - إذا كانت القيمة `null`: تعرض بطاقة تنبيه صريحة (`لا يوجد نص مستقل لهذه الآية في هذه النسخة...`) ولا تعرض أي نص بديل ثابت.

---

## 2. مصدر الملفات المحلية وبصمات SHA-256 للملفات على الهاتف

تم حساب بصمة `SHA-256` مباشرةً داخل مساحة التطبيق على الهاتف (`adb shell run-as com.zadaldhaker.app sha256sum`) ومقارنتها بالملفات المسحوبة للفحص:

| التفسير (`pack_id`) | المسار المحلي على الهاتف | مصدر التنزيل الموثّق في الكتالوج | الحجم (بايت) | عدد الآيات | بصمة `SHA-256` للملف `.json.gz` (على الهاتف = المسحوب) |
|---|---|---|---|---|---|
| **مفاتيح الغيب للرازي (`tafsir-al-razi`)** | `app_flutter/quran_packs/tafsir_tafsir-al-razi.json.gz` | `meibassam/Quran-Data-JSON` (`tafsir/ar/tafsir-al-razi/001..114.json` عبر `cdn.jsdelivr.net` / `raw.githubusercontent.com`) | `11,983,224` | `6,236` (`114` سورة) | `1276eb7dc7b4d73ce67e8d7e03e22fdcfff4402933ec4d5db470c58eeceb7095` |
| **مدارك التنزيل للنسفي (`tafsir-al-nasafi`)** | `app_flutter/quran_packs/tafsir_tafsir-al-nasafi.json.gz` | `meibassam/Quran-Data-JSON` (`tafsir/ar/tafsir-al-nasafi/001..114.json` عبر `cdn.jsdelivr.net` / `raw.githubusercontent.com`) | `1,814,284` | `6,159` (`114` سورة) | `80e7356819a7cb72d817d6a98f20f4fe52ac647198ad00f51683b9419b770cb7` |

---

## 3. إثبات تطابق النصوص (الملف المحلي مقابل النص المعروض فعلياً في الواجهة)

تم استخراج النص الخام مباشرة من ملف `.json.gz` الموجود على الهاتف، ومقارنته **حرفاً بحرف وبصمةً ببصمة (`SHA-256`)** مع النص المستخرج مباشرةً من شجرة واجهة Android الفعلية (`uiautomator dump /sdcard/ui.xml` للعنصر `SelectableText`) **أثناء فصل الإنترنت بالكامل وبعد `am force-stop`**:

| التفسير | المفتاح (`surah:ayah`) | طول النص المحلي | طول النص المعروض في UI | بصمة `SHA-256` للنص في الملف المحلي | بصمة `SHA-256` للنص المعروض في UI | التطابق الحرفي (`exact_match`) |
|---|---|---|---|---|---|---|
| **الرازي (`tafsir-al-razi`)** | `1:1` | `921` حرفاً | `921` حرفاً | `d26f43b09b9b4127b5a23d7680a60b2ed2361e718447e6a280f771abf867eed3` | `d26f43b09b9b4127b5a23d7680a60b2ed2361e718447e6a280f771abf867eed3` | **EXACT MATCH (PASS)** |
| **الرازي (`tafsir-al-razi`)** | `2:6` | `50,412` حرفاً | `50,412` حرفاً | `809c835e88e19e74d76dda9086533fa82b1284bd6ed3d05a2a695bce7492a88e` | `809c835e88e19e74d76dda9086533fa82b1284bd6ed3d05a2a695bce7492a88e` | **EXACT MATCH (PASS)** |
| **الرازي (`tafsir-al-razi`)** | `2:70` | `6,030` حرفاً | `6,030` حرفاً | `5fd49c37539b739a0c55f4de469694bc089a375ba9d643bdbae9b2e87c85b5ce` | `5fd49c37539b739a0c55f4de469694bc089a375ba9d643bdbae9b2e87c85b5ce` | **EXACT MATCH (PASS)** |
| **النسفي (`tafsir-al-nasafi`)** | `1:1` | `8,107` حرفاً | `8,107` حرفاً | `c3fe17df0c9b31466444aa320a97ab6bf175b0182d33b6704a568a356c0a20a5` | `c3fe17df0c9b31466444aa320a97ab6bf175b0182d33b6704a568a356c0a20a5` | **EXACT MATCH (PASS)** |
| **النسفي (`tafsir-al-nasafi`)** | `2:4` | `1,747` حرفاً | `1,747` حرفاً | `62f3e66097db2ecbae63a71303eda79711e5c241ac7d34275b886b36766fdf0e` | `62f3e66097db2ecbae63a71303eda79711e5c241ac7d34275b886b36766fdf0e` | **EXACT MATCH (PASS)** |
| **النسفي (`tafsir-al-nasafi`)** | `2:6` | `2,376` حرفاً | `2,376` حرفاً | `e3a814f24cd30e92385698efb5d448f3b2eaf254749a946f634b28fb3d887696` | `e3a814f24cd30e92385698efb5d448f3b2eaf254749a946f634b28fb3d887696` | **EXACT MATCH (PASS)** |

**النتيجة:** تطابق **`6 / 6`** بنسبة **100%** حتى على مستوى البايت الواحد (بما في ذلك نص الرازي الطويل لآية `2:6` البالغ `50,412` حرفاً).

---

## 4. نتائج فحص `Hardcoded` و`Mock Data` في كود التطبيق الإنتاجي (`lib/`)

تم إجراء مسح نصي شامل لجميع ملفات Dart في `lib/` بالكامل (`lib/quran/` وبقية المجلدات الإنتاجية) للبحث عن:
- مصطلحات `mock`, `fake`, `stub`, `dummy`.
- أي استيراد لمسار `test/`.
- مقاطع نصوص من تفاسير الرازي والنسفي (`باءُ الإلْصاقِ`, `اعْلَمْ أنَّ في الآيَةِ مَسائِلَ`, `مُؤْمِنُو أهْلِ الكِتابِ`, `قَفّى عَلى أثَرِهِ`, `تَسُرُّ النّاظِرِينَ`, `سُورَةُ الفاتِحَةِ`).
- خرائط ثابتة تربط آيات بنصوص تفسير أو Fallback نصي ثابت عند فشل قراءة الملف.

**النتائج:**
- **`ALL_LIB_HITS = 0`** (صفر مطابقات في كامل `lib/`).
- ملف الكتالوج `lib/quran/models/quran_tafsir_catalog.dart` يحتوي على البيانات الوصفية فقط (المعرّف، الاسم، المؤلف، رابط المصدر، الترخيص، عدد الآيات المتوقع) ولا يحتوي على أي نص تفسير لآية واحدة.
- التفاسير المدمجة (`muyassar`, `saadi`) معزولة صراحةً بالشرط `if (packId == 'saadi' || packId == 'muyassar')` ولا تُستخدم أبداً كبديل (Fallback) لأي تفسير قابل للتنزيل.

---

## 5. نتائج اختبار Offline ومراقبة عدم وجود طلبات شبكة

1. تم إيقاف الاتصال بالشبكة بالكامل على الهاتف: `svc wifi disable` و`svc data disable` وتأكيد `Active default network: none`.
2. تم مسح سجل النظام (`adb logcat -c`) ثم تنفيذ `am force-stop com.zadaldhaker.app` لمسح الذاكرة المؤقتة، وإعادة تشغيل التطبيق دون إنترنت.
3. تم فتح جميع الآيات الست (الرازي `1:1`, `2:6`, `2:70` والنسفي `1:1`, `2:4`, `2:6`) والتحقق من تطابق SHA-256 بنسبة `6/6`.
4. بفحص `adb logcat -d` بحثاً عن `jsdelivr`, `githubusercontent`, `quranenc`, `HttpClient`, `SocketException`, `tafsir`: **صفر طلبات شبكة** صادرة من تطبيق `com.zadaldhaker.app` لاسترجاع أي نص تفسير.
5. تم إعادة تشغيل الـ Wi-Fi بعد انتهاء الاختبار (`svc wifi enable`).

---

## 6. نتائج اختبار حذف ملف التفسير في بيئة اختبارية معزولة

دون المساس بأي ملفات مستخدم على الهاتف، تم تنفيذ اختبار معزول على قاعدة بيانات SQLite في الذاكرة (`RamadanDatabase.openInMemoryForTest`) ومجلد مؤقت (`Directory.systemTemp`) ثم حذف ملف الاختبار المؤقت فور انتهائه:

1. إنشاء وتسجيل ملف محلي مضغوط لكل من `tafsir-al-razi` و`tafsir-al-nasafi` -> `getTafsirText(..., 1, 1)` أعادت النص الحرفي الموجود داخل الملف.
2. حذف الملفين الفعليين (`.json.gz`) من القرص ومسح الكاش (`resetCacheForTest()`).
3. استدعاء `getTafsirText('tafsir-al-razi', 1, 1)` و`getTafsirText('tafsir-al-nasafi', 1, 1)` -> أعاد كلاهما **`null`** (صفر نصوص ثابتة بديلة).
4. بناء واجهة `DynamicTafsirPacksSection` مع `tafsir-al-razi` محدداً بعد حذف الملف -> عرضت الواجهة رسالة عدم توفر النص (`لا يوجد نص مستقل لهذه الآية...`) ولم تعرض أي نص بديل ثابت (**`All tests passed!`**).

---

## القرار النهائي

**`PASS — PROVENANCE VERIFIED`**

ثبت بأدلة كودية وكريبتوغرافية (`SHA-256`) وميدانية (`Offline + force-stop`) واختبارية (حذف الملف المعزول) أن النصوص المعروضة في واجهة التفسير لتفسيري الرازي والنسفي تُقرأ حصراً وحرفياً من ملفات التفاسير المحمّلة محلياً، مع خلو مسار التطبيق الإنتاجي من أي نصوص تفسير ثابتة (`Hardcoded`) أو `Mock Data` أو Fallback بديل.
