# Syntax Sources Research — البحث العلمي والتقني لمصادر النحو وشجرة العلاقات النحوية

**المشروع:** زاد الذاكر (`E:\zad_aldhaker`)  
**تاريخ البحث والاطلاع:** 2026-12-17  
**خط الأساس الحالي:** `assets/quran/quran_syntax_tree.tsv.gz` (`NoorBayan/Quranic` — EQTB): `76,653` كلمة، `106,781` علاقة نحوية، `115` دوراً نحوياً، `6,218` آية (`18` آية حروف مقطعة غير مغطاة و`776` كلمة دون علاقات).

---

## التمييز المنهجي بين أنواع المصادر النحوية

1. **Dependency Treebank (شجرة اعتمادية):** تحدد لكل كلمة/مقطع **رأساً/عاملاً (`headWordPos`)** وعلاقة نحوية موجهة، مما يسمح ببناء شجرة `AyahSyntaxTreeView` التفاعلية.
2. **Constituency / Hybrid Treebank (شجرة مكونات أو هجينة):** تمثل الجمل والعبارات الهرمية مع أو بدون روابط اعتمادية.
3. **Syntactic Annotation (تعليق أدوار نحوية):** تعطي لكل كلمة دورها النحوي (فاعل، مفعول به...) مع أو بدون مؤشر رقمي دقيق للرأس (`head`).
4. **Traditional Quranic I'rab (كتب الإعراب التراثية النصية):** نصوص إعراب كاملة للآية (مثل العكبري، السمين الحلبي، النحاس، الدعاس)؛ مصدر معرفي غني لكنها **ليست بديلاً مباشراً** لشجرة Dependency Tree دون هندسة استخراج وتحويل ضخمة.

---

## المصادر المكتشفة وتقييمها

### 1. MASAQ — Morphologically-Analyzed and Syntactically-Annotated Quran (Sawalha et al., 2024/2025)
- **النوع:** Morphosyntactic Dataset / Syntactic Annotation (مع خصائص تدعم Dependency Parsing).
- **الجهة والبحث:** Majdi Sawalha, Faisal Alshargi, Sane Yagi, Abdallah T. AlShdaifat, Bassam Hammo — Mendeley Data + ACL Anthology (*MASAQ Parser*, 2024/2025).
- **الترخيص:** **`CC BY 3.0`**.
- **الخصائص الموثّقة:**
  - تغطي كامل القرآن بأكثر من **`123,000` وظيفة نحوية** و**`72` دوراً نحوياً** مستندة إلى منهجية الإعراب العربي التقليدي (تضم `20` عموداً في ملفات TSV/CSV/JSON/SQLite).
  - تشمل تحليلاً صرفياً مصاحباً موحداً (`131K+` مدخل مقطعي) فوق نص `Tanzil.net`.
- **نقاط تحتاج تحققاً مباشراً من ملف Mendeley Data الخام (`Partially Verified`):**
  - هل تتوفر أعمدة **رقم كلمة الرأس (`headWordPos`)** والعوامل المقدّرة `(*)` صراحةً لجميع المقاطع بما يبني شجرة `Parent -> Selected -> Dependents` مباشرةً، أم أن الطبقة النحوية تقتصر على أدوار نحوية (`Syntactic Role`) وعلاقات جزئية؟ (لم يُنزّل ملف Mendeley Data الخام في هذا الفحص لعدم توفر رابط تنزيل مباشر غير محمي بـ JS).
- **الاستقلال عن QAC:** مستقل منهجياً عن QAC (مبني على Tanzil ومنهجية الإعراب وSALMA) مع ضرورة التحقق من ملف البيانات الخام.

---

### 2. Extended Quranic Treebank — EQTB (`NoorBayan/Quranic` — المصدر الحالي)
- **النوع:** Hybrid Constituency–Dependency Treebank (صيغة CoNLL-X موسّعة بـ 43 عموداً).
- **الجهة والبحث:** Wadee A. Nashir, Abdulqader M. Mohsen, Asma A. Al-Shargabi, Mohamed K. Nour, Badriyya B. Al-Onazi — منشور عبر Mendeley Data / `ust.edu.ye` و[`https://github.com/NoorBayan/Quranic`](https://github.com/NoorBayan/Quranic).
- **الترخيص وسلسلة المنشأ (حقيقة حاسمة اكتُشفت في هذا البحث):**
  - رخصة المشروع: **`CC BY 4.0`** (في الإصدار الأكاديمي) و**`MIT`** (على GitHub).
  - **ولكن التوثيق الرسمي لـ EQTB ينص صراحةً:** أن البيانات تدمج مكونات من مصادر سابقة (**منها Quranic Arabic Corpus وTanzil**)، وأن **المكونات المأخوذة من طرف ثالث تظل خاضعة لتراخيصها الأصلية ومتطلبات إسنادها**!
  - **الاستنتاج:** EQTB **ليس مستقلاً قانونياً عن QAC** (لا في تقسيم الكلمات الـ 77,429 ولا في المكونات الصرفية/البنيوية الموروثة)، ويظل مصنفاً **`LEGAL REVIEW REQUIRED`** (أو **`BLOCKED`** إذا ثبت اشتقاق شجرة الاعتمادية نفسها من QADT الخاضعة لـ GPL).

---

### 3. Quranic Arabic Dependency Treebank — QADT (`corpus.quran.com` / `kaisdukes`)
- **النوع:** Dependency Treebank (المعيار التاريخي الأول).
- **الجهة والبحث:** Kais Dukes (University of Leeds), LREC 2010 (`L10-1192`).
- **الترخيص:** **`GNU GPL`** + شرط `CHANGING IT IS NOT ALLOWED` في QAC v0.4.
- **الاستقلال عن QAC:** هو جزء من QAC نفسه -> **`BLOCKED`** كبديل قانوني لتطبيق مغلق المصدر.

---

### 4. Universal Dependencies Arabic Treebanks (`UD_Arabic-PADT`, `UD_Arabic-NYUAD`, `UD_Arabic-PUD`)
- **النوع:** Dependency Treebank وفق معيار UD.
- **المصدر:** [`https://github.com/UniversalDependencies`](https://github.com/UniversalDependencies)
- **الترخيص:** `CC BY-NC-SA 3.0` / `CC BY-SA 4.0` (PADT/NYUAD) مع تبعية لـ Penn Arabic Treebank (LDC التجاري) في NYUAD.
- **التغطية للقرآن:** **`0` آيات قرآنية** (مخصصة للعربية الفصحى المعاصرة والأخبار فقط) -> **`Not Available`** كبديل للقرآن الكريم.

---

### 5. كتب الإعراب التراثية الكلاسيكية (مصدر معرفي مكمل — ليس شجرة اعتمادية)
- **أمثلة متوفرة فعلياً في مكتبة التطبيق القابلة للتنزيل:**
  - *التبيان في إعراب القرآن* لأبي البقاء العكبري (ت 616هـ) — `4,992` آية (ملكية عامة تاريخية).
  - *الدر المصون في علوم الكتاب المكنون* للسمين الحلبي (ت 756هـ) — `6,236` آية (ملكية عامة تاريخية).
  - *إعراب القرآن* لأبي جعفر النحاس (ت 338هـ) — `5,911` آية (ملكية عامة تاريخية، متاح في `Quranpedia`).
- **التقييم:** مصادر علمية موثوقة وملكية عامة (`CONDITIONAL` بالإسناد)، لكنها **نصوص نثرية غير مهيكلة**؛ لا تصلح بديلاً مباشراً لشجرة `AyahSyntaxTreeView` دون بناء محلل استخراجي، لكنها بديل آمن وممتاز لـ **«عرض إعراب الآية النصي»** إذا تقرر تعليق أو استبدال شجرة EQTB.
