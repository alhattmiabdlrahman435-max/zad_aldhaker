# 03 — التحقق المستقل من التراخيص وسلاسل المنشأ (Licensing & Provenance Verification)

**تاريخ التحقق المباشر من المصادر الأصلية:** 2026-12-17  
**ملاحظة منهجية:** يقتصر هذا التقرير على توثيق الأدلة النصية والروابط الرسمية وتقييم المخاطر التقنية-القانونية، ولا يمثل حكماً قانونياً نهائياً؛ وقد فُصل بدقة بين ترخيص الكود وترخيص البيانات وحقوق النص القرآني وحقوق التعليقات اللغوية.

---

## سجل التراخيص الموثّق من المصادر الأصلية

### 1. MAQAM (`CAMeL-Lab/MAQAM-Quranic-Corpus`)
| العنصر | النتيجة الموثّقة |
|---|---|
| **الاسم الرسمي** | MAQAM: A Richly Annotated Corpus for Quranic Arabic Morphological Analysis and Disambiguation |
| **مالك البيانات** | New York University Abu Dhabi (CAMeL Lab) — Mostafa Saeed, Nizar Habash وآخرون |
| **ترخيص المستودع (الكود)** | `MIT License` (`Copyright (c) 2026 New York University Abu Dhabi`) |
| **ترخيص البيانات المعلن** | `CC BY 4.0` (`https://creativecommons.org/licenses/by/4.0/`) |
| **مصادر الطرف الثالث المدمجة** | 1) **Tanzil Project** (`CC BY 3.0`) للنص العثماني والإملائي (مذكور في README). 2) **`QAC` (Quranic Arabic Corpus)** — **مُثبت في القسم 5.1 و5.2 و5.5 من الورقة (`2026.arabicnlp-main.11.pdf`) ولم يُذكر في قسم الترخيص بالـ README!** 3) **`CAMeL Morph`** (مطور داخلياً بـ CAMeL Lab). |
| **الاستخدام التجاري وإعادة التوزيع** | **غير محسوم قانونياً (`LEGAL REVIEW REQUIRED`)** — لأن `CC BY 4.0` يسمح تجارياً، **لكن استخراج ومزامنة سمات `QAC` (القسم 5.2) ينقل شبهة تبعية `GNU GPL` + `No-Change` ما لم يثبت قانونياً أن المزامنة المخرجة من `CAMeL Morph` أزالت الأثر الحقوقي لـ QAC**. |
| **الإسناد والتعديلات** | إسناد NYU Abu Dhabi + رابط CC BY 4.0 + الاستشهاد بالورقة + إسناد Tanzil + بيان التعديلات. |
| **الأدلة** | `github.com/CAMeL-Lab/MAQAM-Quranic-Corpus/blob/main/README.md` + `aclanthology.org/2026.arabicnlp-main.11.pdf` (ص 4–6). |

---

### 2. MASAQ (University of Jordan — Sawalha et al.)
| العنصر | النتيجة الموثّقة |
|---|---|
| **الاسم الرسمي** | MASAQ: Morphologically-Analyzed and Syntactically-Annotated Quran Dataset (Version 6, 2024-12-09) |
| **مالك البيانات** | Majdi Sawalha, Faisal Alshargi, Sane Yagi, Abdallah T. AlShdaifat, Bassam Hammo (University of Jordan) |
| **ترخيص المستودع / البيانات الفعلي** | **`CC BY-NC 3.0` (`Attribution-NonCommercial 3.0 Unported`)** — موثّق حرفياً في Mendeley Data API! |
| **مصادر الطرف الثالث المدمجة** | نص **Tanzil Project** (`CC BY 3.0`). لم يثبت استخدام QAC في الورقة (`2025.clrel-1.7.pdf`). |
| **الاستخدام التجاري** | **ممنوع بدون إذن مكتوب (`BLOCKED` للتجاري / `PERMISSION REQUIRED`)** بنص الرخصة: *"do not use the material for commercial purposes"*. |
| **إعادة التوزيع غير التجاري** | مسموح مع الإسناد وذكر التعديلات وعدم الاستخدام التجاري. |
| **الإسناد والتعديلات** | إسناد المؤلفين والورقة + رابط `creativecommons.org/licenses/by-nc/3.0`. |
| **الأدلة** | `https://data.mendeley.com/public-api/datasets/9yvrzxktmr` + `https://aclanthology.org/2025.clrel-1.7.pdf`. |

---

### 3. Quranic Arabic Corpus (`QAC v0.4`) و`mustafa0x/quran-morphology`
| العنصر | النتيجة الموثّقة |
|---|---|
| **الاسم الرسمي** | Quranic Arabic Corpus v0.4 (ومشتقه `mustafa0x/quran-morphology`) |
| **مالك البيانات** | Kais Dukes (`Copyright (C) 2011`), Language Research Group, University of Leeds |
| **ترخيص البيانات** | **`GNU General Public License`** + شروط إضافية: **`CHANGING IT IS NOT ALLOWED`** + إلزام رابط `http://corpus.quran.com` |
| **مصادر الطرف الثالث المدمجة** | نص Tanzil Project (`CC BY 3.0`). |
| **الاستخدام التجاري / التطبيق المغلق** | **`BLOCKED`** — تعارض مباشر بين شرط عدم التعديل وتعديلات `mustafa0x` + التزامات Copyleft غير المحسومة للتطبيقات مغلقة المصدر. |
| **الأدلة** | `https://corpus.quran.com/download/` + `https://github.com/mustafa0x/quran-morphology/blob/master/README.md`. |

---

### 4. Extended Quranic Treebank — EQTB (`NoorBayan/Quranic`)
| العنصر | النتيجة الموثّقة |
|---|---|
| **الاسم الرسمي** | Extended Quranic Treebank (EQTB) / The Quranic Treebank |
| **مالك البيانات** | Wadee A. Nashir, Abdulqader M. Mohsen, Asma A. Al-Shargabi, Mohamed K. Nour, Badriyya B. Al-Onazi (`NoorBayan`) |
| **ترخيص المستودع / البيانات** | `MIT License` (GitHub `2025 NoorBayan`) / `CC BY 4.0` (الإصدار الأكاديمي) |
| **مصادر الطرف الثالث المدمجة** | يصرّح التوثيق الرسمي (`ust.edu.ye`) بدمج مكونات من **QAC** و**Tanzil** مع النص الصريح بأن **مكونات الطرف الثالث تظل خاضعة لتراخيصها الأصلية**. |
| **الاستخدام التجاري / التطبيق المغلق** | **`LEGAL REVIEW REQUIRED`** (و**`BLOCKED`** إن ثبت اشتقاق العلاقات النحوية نفسها من QADT الخاضعة لـ QAC). |
| **الأدلة** | `github.com/NoorBayan/Quranic/blob/main/LICENSE`, `README.md`, وتوثيق `ust.edu.ye`. |

---

### 5. QuranMorph (`SinaLab` — جامعة بيرزيت)
| العنصر | النتيجة الموثّقة |
|---|---|
| **الاسم الرسمي** | QuranMorph (`arXiv:2506.18148`, 2025) |
| **مالك البيانات** | SinaLab — Birzeit University (Diyam Akra, Tymaa Hammouda, Mustafa Jarrar) |
| **ترخيص البيانات** | **`CC BY 4.0`** (مذكور في الورقة ومنصة SinaLab) |
| **مصادر الطرف الثالث المدمجة** | معجم **Qabas** ووسوم **SAMA/Qabas** (مملوكة/مفتوحة من SinaLab) + النص القرآني. **مستقل عن QAC** (تعليق يدوي من 3 لغويين). |
| **الاستخدام التجاري / التطبيق المغلق** | **مسموح مع الإسناد (`CONDITIONAL` / `CLEAR`)** — مع ملاحظة أننا لم نفحص ملف البيانات الخام محلياً بعد (`PARTIALLY VERIFIED`). |
| **الأدلة** | `https://arxiv.org/abs/2506.18148` + `https://sina.birzeit.edu/quran`. |

---

### 6. كتب الإعراب التراثية الكلاسيكية (العكبري، السمين الحلبي، النحاس)
| العنصر | النتيجة الموثّقة |
|---|---|
| **مالك النص الأصلي** | **ملكية عامة تاريخية** (الوفيات: النحاس 338هـ، العكبري 616هـ، السمين الحلبي 756هـ) |
| **ترخيص التغليف الرقمي** | `MIT` لهيكلة JSON في `meibassam/Quran-Data-JSON`؛ **حقوق الطبعة/التحويل الرقمي** من `Quranpedia` تشترط ذكر `Quranpedia.net` مع رابط. |
| **الاستخدام التجاري / التطبيق المغلق** | **مشروط (`CONDITIONAL`)** بالإسناد ورابط `Quranpedia.net` والتحقق من خلو النص من هوامش محققين معاصرين. |
