# 01 — المراجعة النقدية المستقلة لمصدر MAQAM (البيانات الصرفية)

**المصدر المفحوص:** `CAMeL-Lab/MAQAM-Quranic-Corpus` (جامعة نيويورك أبوظبي — CAMeL Lab)  
**تاريخ التحقق المباشر:** 2026-12-17  
**الأدلة المباشرة المفحوصة:**
1. الورقة العلمية الكاملة (`13` صفحة): [`https://aclanthology.org/2026.arabicnlp-main.11.pdf`](https://aclanthology.org/2026.arabicnlp-main.11.pdf) (تم تنزيلها وفحص القسم 5 بالكامل + قسم Ethics).
2. المستودع الرسمي وملف `README.md` و`LICENSE`: [`https://github.com/CAMeL-Lab/MAQAM-Quranic-Corpus`](https://github.com/CAMeL-Lab/MAQAM-Quranic-Corpus).
3. الملف الخام الكامل: `data/MAQAM Dataset.csv` (`12,527,023` بايت — تم فحصه برمجياً سطراً بسطر في بيئة معزولة).

---

## 1. الإجابة الحاسمة على سؤال الاستقلال عن QAC

- **الادعاء المفحوص (من التقارير السابقة):** أن `MAQAM` مستقل عن `QAC` أو أنه «مستقل بحسب إقرار الترخيص الرسمي».
- **نتيجة المراجعة:** **`CONTRADICTED`** (مُفنَّد بالدليل القاطع من الورقة الأصلية).
- **الدليل الحرفي من الورقة (`2026.arabicnlp-main.11.pdf`، القسم 5، الصفحات 4–6):**
  - **القسم 5.1 (`Imla’i-Uthmani Spelling Alignment`، ص 4):** *"We therefore perform a token-level alignment between the two representations... which is later used to map the morphosyntactic annotations from the **QAC** to the corresponding tokens."*
  - **القسم 5.2 (بعنوان صريح: `5.2 QAC Feature Extraction`، ص 5):** *"After obtaining the alignment... we extract the corresponding annotations from the **QAC corpus** for each aligned word. Since QAC follows a different annotation scheme, we convert its analyses into unified feature-value pairs and then enrich them using an extended version of EMAD."*
  - **القسم 5.3 (`Manual Annotation`، ص 5):** تم التعليق اليدوي **فقط** لـ **5 سمات معجمية**: `lex` (اللمّة)، `pos` (قسم الكلام الدقيق)، `stemgloss` (المعنى الإنجليزي)، `root` (الجذر)، و`rat` (العاقل/غير العاقل) عبر كامل القرآن (`Q-All`)، مع تحقق يدوي كامل لـ `Q-Test` فقط.
  - **القسم 5.5 (`Synchronization`، ص 6):** *"On one side, we use the **enriched QAC annotations** together with the manually annotated lemma, POS, and gloss. On the other side, we generate candidate analyses using CAMeL Morph..."*
- **الاستنتاج الموثّق:**
  - تطابق الإحداثيات (`77,429 / 77,429` بفارق `0`) **ليس صدفة**؛ بل ناتج عن مواءمة مباشرة واستخراج فعلي لسمات `QAC` (`prc0..3`, `enc0..1`, `per`, `asp`, `vox`, `mod`, `gen`, `num`, `stt`, `cas`) ثم مزامنتها مع `CAMeL Morph`!
  - **فجوة ترخيصية خطيرة:** بينما يصرّح `README.md` في GitHub أن البيانات مرخّصة تحت `CC BY 4.0` وأن المصدر النصي هو `Tanzil (CC BY 3.0)` فقط، فإنه **لا يذكر `QAC` أو رخصة `GNU GPL` في قسم الترخيص** رغم استخدامه المباشر في القسم 5.2 و5.5 من الورقة!
- **مستوى الثقة:** **`VERIFIED`** (قراءة مباشرة لنص PDF الرسمي).

---

## 2. التحقق الفعلي من البيانات الخام (`MAQAM Dataset.csv`)

تم فحص جميع السجلات الـ `77,429` برمجياً ومقارنتها بـ `assets/quran/quran_morphology.tsv.gz`:

| البند | النتيجة المتحقّق منها في MAQAM | المقارنة مع ملف التطبيق الحالي (`mustafa0x/QAC`) | الحالة |
|---|---|---|---|
| **عدد السجلات والمواضع الفريدة** | `77,429` سجلاً / `77,429` موضعاً فريداً (`0` تكرارات) | `77,429` موضعاً (`DIFF = 0`) | `VERIFIED` |
| **السور والآيات** | `114` سورة / `6,236` آية | `114` سورة / `6,236` آية | `VERIFIED` |
| **الجذور (`root`)** | `1,729` جذراً فريداً؛ `50,841` كلمة بجذر؛ `26,588` كلمة بوسم `NTWS` (بلا جذر: حروف/ضمائر/إشارة) | `1,651` جذراً (`50,268` كلمة بجذر؛ `27,161` بلا جذر) | `VERIFIED` |
| **اللمّات (`lex`)** | `4,570` لمّة فريدة؛ تغطية `77,429 / 77,429` (`100%`) | `4,776` لمّة؛ `76,572` كلمة (`857` بلا لمّة) | `VERIFIED` |
| **أقسام الكلام (`pos`)** | `32+` وسماً دقيقاً (`noun`, `verb`, `prep`, `adj`, `noun_prop`, `pron_rel`, `part_neg`, `conj_sub`...) | `3` وسوم رئيسية (`N, P, V`) + وسوم فرعية داخل `features` | `VERIFIED` |
| **السوابق واللواحق (متعددة المقاطع)** | `35,482` كلمة متعددة المقاطع (`23,833` بسوابق `prc0..3`، `14,346` بلواحق `enc0..1`) ممثلة **عمودياً** (في نفس الصف) لا كصفوف مقطعية منفصلة | `130,030` سجل مقطع منفصل بنص كل مقطع حرفياً (`بِ` + `سْمِ`) | `VERIFIED` |
| **الحالة الإعرابية (`cas`)** | `37,687` كلمة معربة (`g`: `14,398`، `a`: `10,188`، `n`: `9,996`، `u` غير محدد: `3,105`) و`39,742` `na` | `NOM/ACC/GEN/MOOD` | `VERIFIED` |
| **الرسم العثماني والإملائي** | يوفر 4 أعمدة (`tanzil_imlaay`, `tanzil_uthmani`, `tanzil_diac_imlaay`, `tanzil_diac_uthmani`) | نص مقطعي عثماني فقط | `VERIFIED` |
| **ملاحظة جودة مكتشفة في الفحص الفردي** | في `1:1:1` (`بِسْمِ`): عمود `stem` يحتوي على `بِسْمِ` كاملاً رغم وجود `prc1 = bi_prep`؛ وفي `2:3:5` (`ٱلصَّلَوٰةَ`): `stem = صَلَا` (إملائي مقطوع التاء المربوطة) | في QAC: `بِ` (حرف جر) + `سْمِ` (اسم) مفصولان بدقة عثمانية | `VERIFIED` |

---

## 3. التوافق مع التطبيق والتغييرات اللازمة (دون تنفيذ)

- **نقاط القوة:** إحداثيات `77,429` مطابقة 100%؛ يملأ جميع الحقول الأساسية في `WordLinguisticAnalysis` (`root`, `lemma`, `posAr`, `grammaticalCaseAr`, `morphFeaturesAr`).
- **فجوات التحويل المكتشفة في المراجعة النقدية (لم تذكرها التقارير السابقة بدقة):**
  1. **فقدان النص العثماني المفصول لكل مقطع (`WordMorphSegment.text`):** في MAQAM السوابق واللواحق هي **رموز قياسية** (`bi_prep`, `Al_det`, `3ms_poss`) وليست مقاطع مقصوصة من الرسم العثماني، مما يعني أن شريط «التحليل المقطعي» في `WordMorphologySection` سيحتاج توليد نص عربي وصفي للسابقة/اللاحقة (`بِ (حرف جر)`، `الـ (أل التعريف)`) بدلاً من قصّ الرسم العثماني المباشر.
  2. **غياب عمود صريح لوزن الفعل العربي (`VF:1..10`) و`FAM:إِنّ/كَان`:** موجودان في `QuranLinguisticParser` الحالي وغير موجودين كأعمدة مباشرة في MAQAM (يتطلبان استنتاجاً أو استغناءً عن عرض الوزن/العائلة).
  3. **التغييرات البرمجية المطلوبة (للتوثيق فقط — لم تُنفّذ):** كتابة `MaqamLinguisticParser` جديد في `lib/quran/services/` لترجمة وسوم CAMeL (`noun`, `verb`, `prc0..3`, `enc0..1`, `cas`, `asp`, `mod`, `vox`, `stt`)، وتعديل `QuranLinguisticStore._loadAsset()` لقراءة الصيغة الجديدة مع تحديث `sourceAttribution`.
- **ما لم يمكن التحقق منه:** الموقف القانوني النهائي لاستخدام مخرجات «مزامنة QAC + CAMeL Morph» داخل تطبيق تجاري مغلق المصدر (يتطلب رأياً قانونياً متخصصاً).
