# Pre-Comparison Readiness Report — التقرير الموحد لجاهزية مقارنة المصادر البديلة

**المشروع:** زاد الذاكر (`E:\zad_aldhaker` — الفرع `phase1-ui-redesign`)  
**تاريخ الإعداد:** 2026-12-17  
**الهدف:** حسم جاهزية المشروع للانتقال إلى مرحلة مقارنة مصادر البيانات البديلة للصرف القرآني وشجرة العلاقات النحوية.

---

## 1. ملخص الوضع الحالي

يمتلك التطبيق منظومة قرآنية متكاملة تعمل دون إنترنت (`77,429` كلمة صرفية، `76,653` كلمة / `106,781` علاقة نحوية، `24` تفسيراً وكتاب إعراب مدمجاً وقابلاً للتنزيل، ومحرك تتبع صوتي `Tilawa`). معمارياً، طبقة الواجهات (`WordMorphologySection`, `AyahSyntaxTreeView`, `RootOccurrencesSheet`, `ScholarCard`) معزولة جيداً خلف نماذج Dart واضحة (`WordLinguisticAnalysis`, `AyahSyntaxTreeNode`). لكن على مستوى **البيانات والتراخيص**، كشف التدقيق المباشر عن ارتباط حرج ببيانات `QAC v0.4` وتعارض قانوني يمنع اعتماد ملف الصرف الحالي في تطبيق تجاري مغلق المصدر.

---

## 2. مصادر البيانات المعتمدة حالياً

- **الصرف:** `assets/quran/quran_morphology.tsv.gz` (`mustafa0x/quran-morphology` ← `QAC v0.4`).
- **شجرة الإعراب:** `assets/quran/quran_syntax_tree.tsv.gz` (`NoorBayan/Quranic` — EQTB).
- **المصحف والتجويد والميسّر:** حزمتا `qcf_quran_lite` و`quran_with_tafsir`.
- **التفاسير والعلوم المدمجة:** `tafsir_saadi.json.gz`، `tadabbur_wa_amal.json.gz`، `asbab_al_nuzul.json.gz`، `hadith_per_ayah.json.gz`.
- **التفاسير القابلة للتنزيل (22 كتاباً):** `spa5k/tafsir_api` و`meibassam/Quran-Data-JSON` (عبر `jsDelivr` / `GitHub Raw`).
- **الصوت والتتبع والتوقيتات:** `Tilawa` (MIT) + `cpfair/quran-align` (MIT) + `EveryAyah`.

---

## 3. أهم الاعتماديات البرمجية المكتشفة

1. **الاقتران التشغيلي الحرج بين النحو والصرف:** `QuranSyntaxTreeStore.getAyahSyntaxNodes()` يستدعي `QuranLinguisticStore.instance.getAyahAnalyses()` لجلب نص الكلمات والجذر والنوع والحالة الإعرابية، ويربط العلاقات بنفس إحداثي `surah:ayah:wordPos` الموروث من QAC (`0` كلمات خارج QAC).
2. **ارتباط المحلل الصرفي (`QuranLinguisticParser`) بوسوم QAC/mustafa0x:** القواميس العربية (`_typesAr`, `_particlesAr`, `VF:`, `MOOD:`, `FAM:`) مبنية حرفياً على لغة وسوم QAC.
3. **المحاذاة الحتمية مع `qcf_quran_lite`:** `QuranLinguisticStore.getWordAnalysis()` يستخدم تحقق الهيكل الحرفي (`_normalizeSkeleton`) وعزل الحالات غير المتطابقة (`907` كلمات من أصل `77,631`). أي مصدر صرف بديل بتقسيم كلمات مختلف سيتطلب إعادة معايرة طبقة المحاذاة هذه.

---

## 4. أهم مشكلات التراخيص

1. **`QAC v0.4` (`BLOCKED`):** الفحص المباشر لصفحة `corpus.quran.com/download/` أثبت وجود **قيدين متزامنين**: رخصة `GNU General Public License` + شرط صريح `CHANGING IT IS NOT ALLOWED` + إلزام الإسناد ورابط `http://corpus.quran.com`. هذا يجعل `mustafa0x/quran-morphology` وملفنا المشتق `quran_morphology.tsv.gz` غير صالحين للنشر التجاري المغلق دون استبدال أو تسوية قانونية.
2. **`NoorBayan/Quranic` EQTB (`LEGAL REVIEW REQUIRED`):** رغم أن رخصة المستودع `MIT`، فإنه يرث ترقيم/تقسيم كلمات QAC ويضم في مصدره عمود `features` الصرفي الموروث من QAC، دون توثيق قاطع لسلسلة منشأ العلاقات النحوية (Clean-Room أم مشتقة).
3. **التفاسير والأصول المعاصرة (`PERMISSION REQUIRED`):** ترخيص `MIT` في `spa5k` و`meibassam` يغطي هيكلة JSON فقط ولا يمنح حقوق النشر للنصوص المعاصرة (`المختصر`، `التحرير والتنوير`، `الوسيط`، `السعدي`، `تدبر وعمل`، `صحيح أسباب النزول`).

---

## 5. تصنيف القرارات العملية للبيانات الحالية

### أ) بيانات يمكن الاحتفاظ بها (مع الالتزام بالشروط حيث يلزم)
- **`Tilawa` (`model.onnx`, `ref-v3.json`)** و**`cpfair/quran-align`** و**بيانات المستخدم المحلية**: **`CLEAR`** (تضمين إشعار MIT فقط).
- **التفاسير التراثية الكلاسيكية الـ 17 وكتبا الإعراب التراثيان**: **`CONDITIONAL`** (إسناد المؤلف + إضافة رابط `Quranpedia.net` للكتب المأخوذة منه + التأكد من خلوها من هوامش محققين معاصرين).
- **التفسير الميسّر (KFGQPC)**: **`CONDITIONAL`** (إسناد KFGQPC وحفظ النص والتحقق من شرط الاستخدام التجاري).

### ب) بيانات تحتاج إلى مصدر بديل
- **`assets/quran/quran_morphology.tsv.gz` (`BLOCKED`)** — أولوية قصوى لإيجاد بديل مفتوح الترخيص غير GPL (مثل مصادر CC-BY / MIT / Apache أو بناء طبقة صرفية معتمدة على مصدر نظيف).
- **`assets/quran/quran_syntax_tree.tsv.gz` (`LEGAL REVIEW REQUIRED`)** — يُدرج في المقارنة للبحث عن بديل واضح المنشأ أو للتحقق من إمكانية فصله تشغيلياً وقانونياً عن QAC.

### ج) بيانات تحتاج إلى إذن مكتوب (أو إزالة قبل النشر التجاري)
- التفاسير والأصول المعاصرة: `المختصر` (مركز تفسير)، `التحرير والتنوير`، `الوسيط`، `السعدي`، `الجامع الوجيز`، `تدبر وعمل` (مركز المنهاج)، `صحيح أسباب النزول`، `الأحاديث المرتبطة`.

---

## 6. المعلومات التي لم يتمكن التدقيق من التحقق منها

1. ملفات `LICENSE` الفعلية داخل حزمتي `pub.dev`: `qcf_quran_lite: ^0.0.6` و`quran_with_tafsir: ^1.0.1` (لم تُفحص داخل pub cache المحلي).
2. سلسلة المنشأ الكاملة (Provenance) لبنية العلاقات النحوية داخل `NoorBayan/Quranic` (هل بُنيت العلاقات النحوية من الصفر أم حُوّلت جزئياً من QAC Dependency Treebank).
3. الطبعات المحققة المحددة التي نُقلت منها النصوص التراثية داخل `Quranpedia` و`QUL` (للتأكد من خلوها من حقوق تحقيق معاصرة).
4. رخصة ملف `hadith_per_ayah.json.gz` (مجموعة QH) ومصدر التحويل الرقمي لملف `tafsir_saadi.json.gz`.

---

## 7. المخاطر التي قد تؤثر على مقارنة المصادر البديلة

1. **مخاطر عدم تطابق تقسيم الكلمات (Tokenization Mismatch):** أي بديل صرفي لا يطابق تقسيم `qcf_quran_lite` أو `EQTB` سيؤدي إلى كسر الربط في شجرة الإعراب أو زيادة عدد الكلمات المعزولة (`null`).
2. **فقدان عمق السمات الصرفية:** كثير من المصادر المفتوحة تقدّم الجذر/اللمّة فقط دون التحليل المقطعي (`PREF/SUFF`) أو الحالة الإعرابية (`NOM/ACC/GEN`) أو `MOOD/FAM`، مما يضعف `WordMorphologySection` و`inferVisibleCaseSignAr`.
3. **خطر "إعادة تغليف QAC تحت MIT":** عدة مستودعات GitHub تعيد نشر بيانات QAC v0.4 تحت ملف `LICENSE` يحمل `MIT` دون حق قانوني في تغيير الرخصة؛ يجب فحص المنشأ الحقيقي (Lineage) لكل مرشح بديل لا الاكتفاء بملف `LICENSE`.

---

## 8. قائمة المتطلبات قبل بدء مقارنة المصادر البديلة

- [x] توثيق الجرد الكامل والأرقام الفعلية للصرف (`77,429` كلمة / `130,030` مقطعاً) والنحو (`76,653` كلمة / `106,781` علاقة).
- [x] توثيق خريطة الاعتماد البرمجي وتحليل التأثير الكامل.
- [x] التحقق المباشر من نصوص التراخيص الأصلية (`QAC v0.4`, `mustafa0x`, `NoorBayan`, `spa5k`, `meibassam`, `cpfair`, `Tilawa`).
- [ ] (معيار قبول إلزامي أثناء مرحلة المقارنة القادمة): تحديد معايير اختيار البديل (الترخيص النظيف غير المشتق من QAC، التغطية، تقسيم الكلمات، السمات المطلوبة، حجم الحزمة، والعمل دون إنترنت).

---

## 9. ملخص حالة المحاور الثلاثة والحكم النهائي

| Area | Status | Evidence | Remaining Work |
|---|---|---|---|
| **Data Inventory** | **COMPLETE** | [`data_inventory.md`](file:///E:/zad_aldhaker/docs/data_audit/data_inventory.md) — فحص مباشر لـ `assets/quran/*` و`android/assets` و`pubspec.yaml` وSQLite مع إعادة احتساب جميع الأرقام. | فحص ملفات `LICENSE` داخل `qcf_quran_lite` و`quran_with_tafsir` في pub cache لاحقاً قبل النشر. |
| **Dependency Map** | **COMPLETE** | [`data_dependency_map.md`](file:///E:/zad_aldhaker/docs/data_audit/data_dependency_map.md) — تتبّع فعلي كامل لـ `QuranLinguisticStore`, `QuranLinguisticParser`, `QuranSyntaxTreeStore` وجميع واجهات `lib/quran/widgets/scholarly/` وتحليل التأثير. | لا يوجد عمل متبقٍ قبل المقارنة. |
| **Licensing Assessment** | **COMPLETE** | [`licensing_assessment.md`](file:///E:/zad_aldhaker/docs/data_audit/licensing_assessment.md) — أدلة نصية مباشرة من `corpus.quran.com/download/` و`NoorBayan/Quranic` و`mustafa0x` و`meibassam` و`spa5k` وتصنيف المخاطر الخماسي. | المراجعة القانونية المتخصصة لقضايا QAC/EQTB وطلب أذونات التفاسير المعاصرة قبل النشر التجاري. |

### الحكم النهائي

**`READY FOR DATA COMPARISON`**

جميع المحاور الثلاثة الأساسية (الجرد الفعلي، خريطة الاعتماد البرمجي، وتدقيق التراخيص من المصادر الأصلية) مكتملة وموثّقة بأدلة مباشرة من المشروع والمصادر، ويمكن الآن الانتقال إلى مرحلة مقارنة مصادر البيانات البديلة وفق معايير واضحة دون تخمين.
