# 02 — المراجعة النقدية المستقلة لمصدر MASAQ (البيانات النحوية والصرفية)

**المصدر المفحوص:** `MASAQ: Morphologically-Analyzed and Syntactically-Annotated Quran Dataset` (مجدي صوالحة وآخرون — الجامعة الأردنية)  
**تاريخ التحقق المباشر:** 2026-12-17  
**الأدلة المباشرة المفحوصة:**
1. الورقة العلمية الكاملة (`9` صفحات): *MASAQ Parser: A Fine-grained MorphoSyntactic Analyzer for the Quran*, ACL Anthology [`https://aclanthology.org/2025.clrel-1.7.pdf`](https://aclanthology.org/2025.clrel-1.7.pdf) (تم تنزيلها وقراءة الصفحات 4–8 بالكامل).
2. واجهة Mendeley Data الرسمية: [`https://data.mendeley.com/public-api/datasets/9yvrzxktmr`](https://data.mendeley.com/public-api/datasets/9yvrzxktmr) (`DOI: 10.17632/9yvrzxktmr` — الإصدار 6 المنشور في `2024-12-09`).

---

## 1. توثيق محاولة الوصول إلى الملفات الخام (الشفافية الكاملة)

- **الملفات المرصودة على Mendeley Data (Version 6):**
  - `MASAQ.tsv` (`18,650,409` بايت)
  - `MASAQ.csv` (`18,650,409` بايت)
  - `MASAQ.db` (`59,199,488` بايت)
  - `MASAQ.json` (`98,447,745` بايت)
- **نتيجة محاولة التنزيل المباشر:** تعذّر تنزيل `MASAQ.tsv` آلياً من الرابط `https://data.mendeley.com/public-files/datasets/9yvrzxktmr/files/df94fd23-...` بسبب استجابة الخادم **`HTTP Error 403: Forbidden`** (حماية Mendeley ضد التنزيل الآلي غير المصحوب بجلسة متصفح).
- **الالتزام المنهجي:** لا ندّعي فحص ملف `MASAQ.tsv` الخام سطراً بسطر، لكن تم التحقق من **البنية الرسمية والترخيص الفعلي** من مصدرين أوليين: **نص الورقة المحكّمة الكاملة (`2025.clrel-1.7.pdf`)** و**البيانات الوصفية الرسمية من Mendeley Data API**.

---

## 2. فحص البنية النحوية — هل MASAQ يوفر Dependency Tree؟

- **الادعاء المفحوص (من التقارير السابقة):** أن MASAQ «أقوى مرشح بديل لشجرة النحو» وأنه يضم `123K+` وظيفة نحوية وربما يحتوي على `headWordPos`.
- **نتيجة المراجعة:** **`CONTRADICTED`** (بالنسبة لكونه بديلاً مباشراً لشجرة الاعتمادية التفاعلية `Dependency Tree`).
- **الأدلة الحرفية من الورقة الرسمية (`2025.clrel-1.7.pdf`، الصفحات 4–8):**
  1. **الجدول 1 (ص 5 — `Profile Summary of MASAQ`):**
     - `Dataset entries (Morphemes)`: **`131,930`**
     - `Instances of syntactic functions (i'rab)`: **`123,565`**
     - `Quran words (before morphemic analysis)`: **`77,408`** *(وليس `77,429`! فارق `21` كلمة عن QAC/MAQAM!)*
     - توزيع الكلمات حسب عدد المقاطع: مقطع واحد `34,909`، مقطعين `31,997`، ثلاث مقاطع `9,175`، أربع `1,154`، خمس `152`، ست `21`.
  2. **القسم 4.2 والجدول 3 (ص 5–7):** يخصص MASAQ **`71` وسماً للدور النحوي** (`PREP`, `PREP_OBJ`, `AGENT`, `OBJ`, `SUBJUNC_PART`, `GEN_CONS`, `EXPLET`...) على مستوى المقطع/الكلمة، بالإضافة إلى **`14` علامة إعراب صريحة** (الجدول 2، ص 6: السكون `17,677`، الفتحة `14,492`، الكسرة `6,392`، الضمة `4,978`، ثبوت النون `1,008`، حذف النون `788`، الفتحة المقدرة `707`، الضمة المقدرة `627`...).
  3. **القسم 5 (ص 7–8 — `MASAQ Parser`):** المحلل المدرّب على MASAQ هو مصنّف وسوم مسطّح (`LinearSVC` / `Random Forest`) يتنبأ بوسم الدور النحوي لكل كلمة (`مفعول به`، `فعل أمر`، `منادى`...) **ولا يبني شجرة رؤوس وتوابع موجهة (`headWordPos`)**!
  4. **القسم 6 (ص 8 — `Ethical Considerations`):** يصرّح المؤلفون صراحةً: *"Another challenge lies in the complexity of structural embedding in Quranic Arabic, which **MASAQ did not fully address due to cost constraints**."*
- **فحص النقاط العشر المطلوبة في البنية النحوية:**

| العنصر النحوي | الحالة في MASAQ | مستوى التحقق |
|---|---|---|
| 1. رقم الكلمة التابعة | موجود (ترتيب تسلسلي للسورة والآية والكلمة والمقطع) | `VERIFIED` (الورقة ص 5) |
| 2. رقم الكلمة الرأس (`headWordPos`) | **غير موجود كبنية شجرة اعتمادية موجهة** (التعليق وسوم أدوار مسطحة) | `VERIFIED` (الورقة ص 5–8) |
| 3. نوع العلاقة / الدور النحوي | موجود (`71` دوراً نحوياً قياسياً) | `VERIFIED` (الورقة ص 5) |
| 4. العلاقات بين الكلمات المتباعدة | غير ممثلة بأسهم `headWordPos` | `VERIFIED` (الورقة ص 6–8) |
| 5. العوامل النحوية المقدّرة `(*)` | غير موثّقة كعقد رؤوس مقدّرة (تذكر فقط الحركات المقدّرة في الجدول 2) | `PARTIALLY VERIFIED` |
| 6. العلاقات بلا رأس ظاهر / الحروف المقطعة | غير مفحوصة في الملف الخام بسبب `HTTP 403` | `UNVERIFIED` |
| 7. التغطية الإجمالية | `77,408` كلمة (`131,930` مقطعاً، `123,565` وظيفة إعرابية) | `VERIFIED` (الورقة ص 5) |

---

## 3. اكتشاف تعارض الترخيص الخطير (`CC BY-NC 3.0` مقابل `CC BY 3.0`)

- **الادعاء المفحوص (من التقارير السابقة):** أن ترخيص MASAQ هو **`CC BY 3.0`** ويسمح بالاستخدام التجاري.
- **نتيجة المراجعة:** **`CONTRADICTED`** (بالدليل المباشر من Mendeley Data API!).
- **الدليل الحرفي من `https://data.mendeley.com/public-api/datasets/9yvrzxktmr` (Version 6, `2026-12-17`):**
  - `short_name`: **`CC BY NC 3.0`**
  - `full_name`: **`Attribution-NonCommercial 3.0 Unported`**
  - `url`: `https://creativecommons.org/licenses/by-nc/3.0`
  - `description`: *"You are free to adapt, copy or redistribute the material, providing you attribute appropriately and **do not use the material for commercial purposes**."*
- **تفسير سبب الخطأ في التقارير السابقة:** الورقة (`2025.clrel-1.7.pdf` ص 4 و8) ذكرت `Creative Commons Attribution 3.0 License` في سياق استخدام نص **Tanzil**، فاختلط ذلك بترخيص بيانات MASAQ نفسها التي نُشرت فعلياً على Mendeley برخصة **غير تجارية (`CC BY-NC 3.0`)**!

---

## 4. المقارنة المباشرة مع EQTB الحالي

- **الحكم القاطع:** MASAQ **ليس بديلاً مباشراً لشجرة EQTB التفاعلية** (`AyahSyntaxTreeView`)؛ لأن EQTB يوفر روابط رأس وتابع موجهة (`headWordPos` + `dependentWordPositions` + `6,074` عاملاً مقدّراً `(*)`)، بينما MASAQ يوفر **وسوم أدوار إعرابية مسطحة (`71` دوراً) وعلامات إعراب ممتازة (`14` علامة)** مع اختلاف في عدد الكلمات (`77,408` مقابل `77,429`) وقيد ترخيصي **`CC BY-NC 3.0`** يمنع الاستخدام التجاري دون إذن مكتوب من المؤلفين (الجامعة الأردنية / د. مجدي صوالحة).
