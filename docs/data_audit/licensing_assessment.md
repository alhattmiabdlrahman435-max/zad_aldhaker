# Licensing Assessment — تدقيق التراخيص وحقوق استخدام البيانات

**المشروع:** زاد الذاكر (`E:\zad_aldhaker` — الفرع `phase1-ui-redesign`)  
**تاريخ الاطلاع والتحقق المباشر من المصادر الأصلية:** 2026-12-17  
**تنويه منهجي:** هذا التقرير تدقيق هندسي-توثيقي للأدلة الموجودة في المصادر الأصلية، ولا يُعدّ فتوى أو حكماً قانونياً نهائياً؛ وقد فُصل فيه بدقة بين الحقائق المثبتة بالنص الحرفي للمصادر والمسائل التي تتطلب مراجعة قانونية متخصصة.

---

## A. فحص Quranic Arabic Corpus (QAC v0.4) وملف `mustafa0x/quran-morphology`

### الحقائق المثبتة من المصدر الأصلي
- **الرابط المفحوص (`2026-12-17`):** [`https://corpus.quran.com/download/`](https://corpus.quran.com/download/)
- **نص الترويسة القانونية الفعلي في QAC v0.4:**
  - `Copyright (C) 2011 Kais Dukes` — Language Research Group, University of Leeds.
  - `License: GNU General Public License` (يربط بـ GNU GPL دون تقييد رقم إصدار محدد داخل الترويسة).
  - **شروط استخدام إضافية منصوص عليها حرفياً (`TERMS OF USE`):**
    1. *"Permission is granted to copy and distribute verbatim copies of this file, **but CHANGING IT IS NOT ALLOWED**."*
    2. *"This annotation can be used in any website or application, provided its source (the Quranic Arabic Corpus) is clearly indicated, and a link is made to `http://corpus.quran.com` to enable users to keep track of changes."*
    3. *"This copyright notice shall be included in all verbatim copies of the text, and shall be reproduced appropriately in all works derived from or containing substantial portion of this file."*
- **المصدر الوسيط المفحوص (`2026-12-17`):** [`https://github.com/mustafa0x/quran-morphology`](https://github.com/mustafa0x/quran-morphology)
  - يصرّح `README.md` حرفياً: *"This is a fork of Quranic Arabic Corpus Morphology v0.4 (`corpus.quran.com`)"*، وأنه يُعاد إنتاجه بتشغيل `bw-to-ar.py` و`apply-changes.py` على `quranic-corpus-morphology-0.4.txt` مع إدخال تعديلات لغوية على الجذور واللمّات والوسوم.
  - لا يوجد ملف ترخيص بديل يغيّر ترخيص QAC الأصلي.

### تحليل الالتزامات والفجوات (فصل الحقائق عن مسائل المراجعة القانونية)
1. **حقائق مثبتة:**
   - ملف `assets/quran/quran_morphology.tsv.gz` مشتق مباشرةً من `mustafa0x/quran-morphology` المشتق من `QAC v0.4`، كما أُجري عليه تحويل صيغة (`\x1e`/`\x1f` + GZip).
   - التطبيق حالياً لا يعرض إشعار حقوق النشر الكامل لـ Kais Dukes ولا الرابط الإلزامي `http://corpus.quran.com`.
   - وجود شرط `CHANGING IT IS NOT ALLOWED` في ترويسة QAC يتعارض حرفياً مع تعديلات `mustafa0x` (`apply-changes.py`) ومع تحويل الصيغة، كما يتعارض مع حرية التعديل في GNU GPL القياسية.
2. **مسائل تتطلب مراجعة قانونية متخصصة (دون استنتاج تلقائي):**
   - هل دمج ملف بيانات مضغوط خاضع لـ GNU GPL داخل حزمة تطبيق مغلق المصدر (`assets/`) يُعدّ "تجميعاً مستقلاً" (Aggregate) أم "عملاً مشتقاً" (Derivative Work) يُلزم بفتح كود التطبيق أو جزء منه؟
   - ما الأثر القانوني للتناقض الداخلي بين ذكر `GNU General Public License` وبين شرط `CHANGING IT IS NOT ALLOWED` في ترويسة QAC؟
   - هل يجوز استخدام البيانات تجارياً داخل تطبيق مغلق المصدر مع الاكتفاء بإسناد `corpus.quran.com` أم يُلزم استبدالها بمصدر غير GPL؟
- **التصنيف:** **`BLOCKED`** (لا يمكن اعتماده للنشر التجاري المغلق قبل الاستبدال أو الحصول على مراجعة قانونية وحل تعارض التعديل/GPL).

---

## B. فحص `NoorBayan/Quranic` (EQTB -> `assets/quran/quran_syntax_tree.tsv.gz`)

### الحقائق المثبتة من المصدر الأصلي (`2026-12-17`)
- **الروابط المفحوصة:** [`NoorBayan/Quranic/LICENSE`](https://raw.githubusercontent.com/NoorBayan/Quranic/main/LICENSE) و[`NoorBayan/Quranic/README.md`](https://raw.githubusercontent.com/NoorBayan/Quranic/main/README.md).
- **ترخيص المستودع المعلن:** **MIT License** (`Copyright (c) 2025 NoorBayan`).
- **البيانات الموروثة والتبعيات على QAC:**
  1. يوثّق `README.md` صراحةً وجود عمود: `` `features`: Original morphological feature string (from source corpus) ``، إلى جانب أعمدة السمات الصرفية (`verb_form`, `prefix`, `suffix`, `verb_aspect`, `nominal_state`, `verb_mood`, `nominal_case`...) التي تطابق مخطط QAC.
  2. بفحص ملفنا المحلي `assets/quran/quran_syntax_tree.tsv.gz`: **لا يحتوي** ملفنا على عمود `features` الصرفي، بل يقتصر على الأعمدة السبعة للعلاقات النحوية العربية (`segmentType`, `segmentText`, `relationAr`, `relationPhraseAr`, `headWordPos`, `headText`, `headPosAr`).
  3. **لكن** ملفنا يرث بالكامل **تقسيم وترقيم كلمات QAC (`77,429` كلمة — `0` كلمات خارج QAC)**، كما يعتمد `QuranSyntaxTreeStore.getAyahSyntaxNodes()` وقت التشغيل على `QuranLinguisticStore` (`quran_morphology.tsv.gz`).
- **ما لم يمكن التحقق منه بالكامل:** ما إذا كانت تعليقات الإعراب النحوي نفسها في EQTB قد بُنيت من الصفر (Clean-Room) أم اشتُقت/حُوّلت من شجرة QAC Dependency Treebank الأصلية؛ فالمستودع لا يوثّق سلسلة المنشأ القانونية (Provenance) لبنية العلاقات نفسها بما يكفي للجزم بأن MIT يغطي جميع الطبقات دون تبعية لـ QAC.
- **التصنيف:** **`LEGAL REVIEW REQUIRED`** (وبسبب ارتباطه التشغيلي الحالي بـ `quran_morphology.tsv.gz` يُعدّ معلقاً بحسم ملف الصرف ومراجعة تبعية QAC).

---

## C. فحص مصادر التفاسير والبيانات القرآنية الأخرى

### 1) المستودعات الوسيطة للتفاسير (`2026-12-17`)
- **[`spa5k/tafsir_api`](https://github.com/spa5k/tafsir_api):** `LICENSE` هو **MIT (`Copyright (c) 2023 Spark`)**. يغطي الكود وهيكلة الـ API فقط، ولا يملك أو يمنح حقوق النشر الأصلية للتفاسير المعاصرة.
- **[`meibassam/Quran-Data-JSON`](https://github.com/meibassam/Quran-Data-JSON):** `LICENSE` هو **MIT (`Copyright (c) 2026 meibassam`)**، ويصرّح `README.md` بوضوح:
  > *"The repository's own work (folder structure, JSON layout, index files, alignment and documentation) is under the MIT License. The texts themselves (tafsirs and translations) belong to their respective authors and publishers."*
  كما ينقل شروط المصادر الأصلية:
  - **Quranpedia (`version 2026-12-01`):** *"Republishing requires naming `Quranpedia.net` as the source with a link."*
  - **QuranEnc:** *"Re-publishing is allowed without modifying, adding to or deleting the content, naming source."*
  - **QUL (`qul.tarteel.ai`):** منصة تجميع مفتوحة؛ تختلف شروط كل كتاب حسب مصدره الأصلي ولم يُتحقق من شروط كل طبعة رقمية منفردة داخل QUL في هذا التدقيق.

### 2) مصفوفة تصنيف المخاطر الكاملة لجميع مجموعات البيانات

| المجموعة / الأصل | ترخيص المستودع | ترخيص النص/البيانات الأصلية | إعادة التوزيع / التجاري / المغلق | شروط الإسناد والتعديل | التصنيف |
|---|---|---|---|---|---|
| **`quran_morphology.tsv.gz`** (`mustafa0x` / `QAC v0.4`) | لا يوجد ترخيص بديل | **GNU GPL** + شرط `CHANGING IT IS NOT ALLOWED` | غير مثبت جوازه في تطبيق مغلق/تجاري؛ التعديل غير مجاز بنص T.O.U | إسناد QAC + رابط `corpus.quran.com` + حفظ الإشعار | **`BLOCKED`** |
| **`quran_syntax_tree.tsv.gz`** (`NoorBayan/Quranic` EQTB) | **MIT** (`2025 NoorBayan`) | إضافات EQTB تحت MIT، لكن تبعية تقسيم/سمات QAC غير محسومة قانونياً | يتطلب مراجعة أثر اشتقاق البنية من QAC وفصله عن `quran_morphology` | إسناد `NoorBayan/Quranic` (MIT) | **`LEGAL REVIEW REQUIRED`** |
| **التفاسير التراثية الكلاسيكية وكتبا الإعراب (17 كتاباً)** (الطبري، ابن كثير، القرطبي، الرازي، النسفي، البيضاوي، البغوي، الجلالين، السيوطي، الشوكاني، الآلوسي، العكبري، السمين الحلبي...) | **MIT** (`spa5k` / `meibassam`) | **ملكية عامة تاريخية** (الوفيات 310هـ–1270هـ)؛ حقوق التحقيق/الطبعة الرقمية غير موثّقة لكل كتاب على حدة | مسموح للنص التراثي؛ يلزم التزام شروط المصدر الرقمي والتحقق من عدم نسخ هوامش محققين معاصرين | إسناد المؤلف + المصدر + **رابط `Quranpedia.net`** للكتب المأخوذة منه | **`CONDITIONAL`** |
| **التفسير الميسّر (مدمج عبر `quran_with_tafsir`)** | غير متحقق من ملف ترخيص الحزمة على pub.dev | إصدار رسمي من **مجمع الملك فهد (KFGQPC)** | متاح للانتفاع غير المعدل؛ الاستخدام التجاري بحاجة لتحقق من شروط KFGQPC | إسناد KFGQPC وعدم تعديل النص | **`CONDITIONAL`** |
| **التفاسير المعاصرة والمؤسسية (`المختصر`، `التحرير والتنوير`، `الوسيط`، `السعدي`، `الجامع الوجيز`)** | **MIT** (`spa5k`) / مدمج | **حقوق نشر معاصرة لمؤلفين/مؤسسات** (مركز تفسير، ورثة ابن عاشور، طنطاوي، طبعة السعدي...) | لا يمنح MIT المستودع إذناً تجارياً للنص المعاصر | يتطلب إذناً صريحاً من الجهة الناشرة أو التحقق من رخصة إتاحة مفتوحة مكتوبة | **`PERMISSION REQUIRED`** |
| **أصول مدمجة معاصرة أخرى (`تدبر وعمل`، `صحيح أسباب النزول`، `الأحاديث المرتبطة`)** | مدمجة محلياً في `assets/quran/` | حقوق جهات/مؤلفين معاصرين (مركز المنهاج، إبراهيم العلي، مجموعة QH) | غير موثّق بترخيص إعادة توزيع تجاري | يتطلب إذناً مكتوباً أو التحقق من رخصة المصدر | **`PERMISSION REQUIRED`** |
| **حزم `pub.dev` (`qcf_quran_lite`, `quran_with_tafsir`)** | لم يُفحص ملف `LICENSE` الفعلي داخل ذاكرة pub cache | نصوص المصحف/الميسّر (KFGQPC) + ترجمة Saheeh International | غير متحقق تفصيلياً بعد | يلزم فحص ملفات `LICENSE` للحزمتين قبل النشر | **`LEGAL REVIEW REQUIRED`** |
| **توقيتات الكلمات (`cpfair/quran-align`)** | **MIT** (`2016 Collin Fair`) | بيانات زمنية (أرقام ms) تحت MIT | مسموح تجارياً وفي تطبيق مغلق | تضمين إشعار MIT (`Collin Fair`) | **`CLEAR`** |
| **محرك التتبع الصوتي (`Tilawa` — `yazinsai/tilawa`)** | **MIT** (`2026 yazinsai`) | الكود والموديل المرفق ضمن المستودع تحت MIT | مسموح تجارياً وفي تطبيق مغلق | تضمين إشعار MIT (`yazinsai`) | **`CLEAR`** |
| **بيانات المستخدم المحلية (`quran_notes`, `quran_mistake_history`, `quran_srs_cards`)** | ملكية المستخدم محلياً | ينشئها المستخدم على جهازه | لا قيود طرف ثالث | لا ينطبق | **`CLEAR`** |
| **الكتب المؤجلة (`أضواء البيان`، `ابن عثيمين`، `الجدول`)** | مستودعات خارجية | محمية بحقوق نشر معاصرة — **غير مدمجة في التطبيق** | ممنوع دمجها دون ترخيص | غير منطبق (مستبعدة) | **`BLOCKED`** |
