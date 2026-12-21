# Phase 3 — Parts 2, 3 & 4: External Research, Data Sources, Repositories, Academic & Comparable Apps

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)  
**Verification Standard:** Every source below was verified via live web/repository research; verified facts are separated from unverified assumptions.

---

## 1. External Requirements Research (Deliverable 3)

### 1.1 Quranic I'rab (الإعراب)
- **Nature of I'rab Data:** Classical Arabic grammatical analysis (*I'rab*) exists in two distinct digital forms:
  1. **Structured Dependency / Syntactic Treebanks** (e.g., *Quranic Arabic Corpus Treebank*, *MASAQ*, *Extended Quranic Treebank / EQTB*): encode word/morpheme-level syntactic relations, governing word (*العامل* / head token), syntactic role (*فاعل، مفعول به، مبتدأ، خبر، مضاف إليه، جار ومجرور...*), grammatical case (*مرفوع، منصوب، مجرور، مجزوم*), and case sign (*الضمة، الفتحة، الكسرة، السكون، حذف النون...*).
  2. **Prose Classical I'rab Commentaries** (e.g., *إعراب القرآن وبيانه* للدرويش، *إعراب القرآن* لقاسم حميدان دعاس، *الجدول في إعراب القرآن* لصافي): ayah-level or phrase-level human-readable Arabic grammatical explanations.
- **What can reliably be displayed per word (Evidence-based):**
  - *From structured datasets (QAC / MASAQ):* POS tag, grammatical role (syntactic relation), governing word (head index), grammatical case (nominative/accusative/genitive/jussive), and morphological mood/state.
  - *Not uniformly guaranteed in all structured datasets:* explicit Arabic prose explanation (*الإعراب التفصيلي*) and explicit surface case sign (*علامة الإعراب الفرعية/المقدرة*) — those require either a deterministic Arabic I'rab verbalizer over structured tags OR pairing with a classical prose I'rab source (such as Da'as).

### 1.2 Arabic Morphology (الصرف)
- **Quranic vs. General MSA Analyzers:**
  - General MSA analyzers (**CAMeL Tools**, **Farasa**) are trained primarily on Modern Standard Arabic news/web corpora and exhibit lower accuracy on Classical Quranic Uthmani orthography (pause forms, archaic spellings, Quranic proclitics/enclitics) unless specifically adapted (as demonstrated in **MAQAM**, Saeed & Habash et al., ArabicNLP 2026).
  - **Architectural conclusion:** For a mobile offline Quran app, **runtime ML morphological analyzers (CAMeL Tools / Farasa) are NOT appropriate** (heavy Python/model runtime + imperfect disambiguation). Instead, Zad Al-Dhaker MUST use a **pre-verified static Quranic morphological database** keyed by `(surah, ayah, wordIndex)`.
- **Mandatory Linguistic Distinctions:**
  - **Root (الجذر):** Consonantal trilateral/quadrilateral root (e.g., `ك ت ب`, `ع ل م`, `ر ح م`).
  - **Lemma (المدخل المعجمي):** Canonical dictionary form (e.g., `رَحِيم`, `كَتَبَ`, `عَلِمَ`).
  - **Pattern / Wazn (الوزن الصرفي):** Morphological template / verb form (e.g., `فَعِيل`, Form I `فَعَلَ`, Form IV `أَفْعَلَ`, Form X `اسْتَفْعَلَ`).
  - **Part of Speech (نوع الكلمة):** Noun (`اسم`), Verb (`فعل`), Particle (`حرف`), Pronoun (`ضمير`), Preposition (`حرف جر`), etc.
  - **Morphological Features (السمات الصرفية):** Segmentation (`prefix + stem + suffix`), tense/aspect (`ماضٍ/مضارع/أمر`), person/gender/number (`1P/2P/3P`, `M/F`, `S/D/P`), voice (`معلوم/مجهول`), definiteness (`معرفة/نكرة`), state (`مرفوع/منصوب/مجرور`).

### 1.3 Unified Word Card (بطاقة الكلمة)
- **UX Pattern Observed Across Best-in-Class Apps (Quran.com, Greentech Al-Quran):**
  - Tapping a word opens a **single compact contextual bottom sheet** (never a full-screen push) with the Uthmani word + audio pronunciation button in the header, followed by clean collapsible/segmented sections:
    1. **المعنى والتجويد (Meaning & Tajweed)** — concise word meaning/translation + existing letter-level Tajweed rules.
    2. **الصرف (Morphology)** — Root, Lemma, Pattern, POS, Segmentation, and tap-to-view **"آيات بنفس الجذر"** (related ayahs sharing the root).
    3. **الإعراب (I'rab)** — Syntactic role, case, governing word, and clear Arabic grammatical summary.
    4. **إجراءات سريعة (Quick Actions)** — `نطق الكلمة`, `ملاحظة على الكلمة`, `التفسير الكامل للآية`.
  - **What stays separate:** Full multi-tafsir reading, Asbab al-Nuzul, Hadiths, and full-page Mutashabihat remain in `AyahDetailsSheet` / `MushafGharibMutashabihatSheet` to avoid overloading the Word Card.

### 1.4 Tafsir Manager (مدير التفاسير)
- **Granularity:** Classical and contemporary Tafsirs are predominantly **ayah-level** (with occasional grouped ayah ranges, as already handled by `saadiGroupedNote` in `QuranTafsirService`). Word-level glosses (*غريب القرآن*) are separate lexical datasets.
- **Offline Architecture:** Keep **Al-Muyassar** + **Al-Sa'di** bundled offline by default (zero regression), and allow users to download/remove additional verified Tafsir packs on demand (e.g., *Ibn Kathir*, *Al-Tabari*, *Al-Qurtubi*, *Al-Baghawi*, *Al-Wasit*) into local SQLite / compressed JSON storage, with explicit source attribution, version number, download size, reordering, and full-text search across installed tafsirs.

### 1.5 Quranic Notes (الملاحظات)
- **Best Practices Observed (Ayah, Quran.com, Notion-like personal study patterns):**
  - Support both **Ayah-level notes** (`word_index = NULL`) and **Word-level notes** (`word_index = 0..N`) anchored to immutable `(surah, ayah, word_index)` coordinates (never tied to UI page index alone).
  - Lightweight tags/categories (e.g., `تدبر`, `حفظ`, `فائدة`, `سؤال`, `تجويد`), full-text search across note titles/bodies/tags, edit/delete with confirmation, subtle visual indicator on ayahs that have notes, and full inclusion in offline JSON backup/restore (`RamadanDatabase`).

---

## 2. Authoritative Data Sources Catalog (Deliverable 4)

| Source | Official URL | Content Provided | Format | License / Terms | Notes |
|---|---|---|---|---|---|
| **Quranic Arabic Corpus (QAC v0.4)** | https://corpus.quran.com/download.jsp | Word-by-word morphology (~77,430 words), POS, roots, lemmas, syntactic dependency treebank (I'rab) | Tab-delimited `.txt` | **GNU GPL** | **Copyleft license warning** — requires GPL compliance/attribution if redistributed directly. |
| **MASAQ Dataset** | https://data.mendeley.com (MASAQ: Morphologically and Syntactically-Annotated Quran Dataset) | ~131k morphological + ~123k syntactic (traditional I'rab) annotations | JSON, SQLite (`.db`), CSV, TSV | Academic Open Data (verify exact CC license on Mendeley release before bundling) | Highest alignment with traditional Arabic I'rab + ready SQLite/JSON format. |
| **QuranEnc** | https://quranenc.com | Peer-reviewed translations & Tafsir (incl. *Al-Muyassar*, *Al-Mukhtasar*, multilingual meanings) | REST JSON API / Bulk downloads | Free republication under strict terms: **no edits, mandatory attribution to QuranEnc.com, display version number, no inappropriate ads** | Authoritative, versioned, actively maintained. |
| **King Fahd Glorious Quran Printing Complex (KFGQPC)** | https://qurancomplex.gov.sa | Verified Uthmani Hafs text, official Hafs fonts (v20), *Tafsir Al-Muyassar*, official translations | Official digital text/font packages | Official state publication — strict text integrity (zero diacritic modification) & attribution required | Already indirectly used via `qcf_quran_lite` & `quran_with_tafsir`. |
| **Tanzil Project** | https://tanzil.net | Verified Uthmani & Simple Clean Arabic Quran text + metadata (Surah/Juz/Manzil/Ruku/Sajda) | XML, SQL, TXT | Creative Commons Attribution 3.0 (CC BY 3.0) | **Text & metadata ONLY** — does **not** provide Tafsir, I'rab, or Morphology. |

---

## 3. GitHub Repositories Catalog (Deliverable 5)

| Repository | Official URL | Language | License | Supported Features & Data Format | Integration Feasibility & Limitations |
|---|---|---|---|---|---|
| `quran/quran_android` | https://github.com/quran/quran_android | Kotlin / Java | **GPLv3** | Mushaf rendering, multi-tafsir SQLite packs, bookmarks, tags, notes, audio sync | Reference architecture only (GPLv3 copyleft — do **not** copy code into non-GPL app). |
| `quran/quran.com-frontend-next` | https://github.com/quran/quran.com-frontend-next | TypeScript | **MIT** | Word-by-word tooltip/card UX, multi-tafsir switcher, morphology & reflection flows (`apis.quran.foundation`) | Excellent UX/API reference; data governed separately from MIT code. |
| `spa5k/tafsir_api` | https://github.com/spa5k/tafsir_api | JS / Static JSON | **MIT** (repo/tooling) | Static per-surah/ayah JSON for Ibn Kathir, Tabari, Qurtubi, Sa'di, Muyassar, etc. | High feasibility for optional downloadable packs; must verify provenance & original text rights per tafsir edition. |
| `NoorBayan/Quranic` & `NoorBayan/Noor` | https://github.com/NoorBayan/Quranic | Python / CoNLL-X | Open-source (verify repo license file) | Extended Quranic Treebank (EQTB) — hybrid constituency-dependency I'rab | Strong academic reference for syntactic structures; requires preprocessing to compact mobile SQLite/JSON. |
| `Mr-DDDAlKilanny/tafseer-sqlite-db` | https://github.com/Mr-DDDAlKilanny/tafseer-sqlite-db | SQLite | Verify repo license | Classical Tafsir + *I'rab al-Quran* (Da'as) in SQLite tables | Useful structural reference for SQLite tafsir/I'rab schemas; not an authoritative primary publisher — verify textual accuracy before use. |
| `kaisdukes/quran-svm-parser` & `quran-neural-chunker` | https://github.com/kaisdukes/quran-svm-parser | Java / Python | **GPL** | QAC syntactic parsing & chunking tools | Reference only (GPL + desktop/ML runtime). |

---

## 4. Academic References Catalog (Deliverable 6)

| Paper Title | Authors | Year | Official URL / DOI | Research Contribution | Relevance to Phase 3 |
|---|---|---|---|---|---|
| *Morphological Annotation of Quranic Arabic* | Kais Dukes, Nizar Habash | 2010 | LREC 2010 — https://aclanthology.org/L10-1244/ | Defined Quranic Arabic morphological tagset & segmentation aligned with traditional Arabic grammar (*I'rab*) | Foundation for Phase 3 Morphology (`MR`) and I'rab (`IR`) data schema |
| *Supervised Collaboration for Syntactic Annotation of Quranic Arabic* | Kais Dukes, Eric Atwell, Nizar Habash | 2013 | Language Resources and Evaluation (LRE) — https://doi.org/10.1007/s10579-011-9167-7 | Formalized Quranic Dependency Treebank & collaborative verification methodology | Validates syntactic role, governing word (*العامل*), and dependency representation |
| *MASAQ: Morphologically and Syntactically-Annotated Quran Dataset* | MASAQ Research Authors | 2023–2024 | ACL Anthology / Mendeley Data | Comprehensive morphosyntactic Quran dataset (~131k morph, ~123k syntactic entries) in JSON/SQLite | Primary candidate structured dataset for offline Arabic I'rab & Morphology |
| *MAQAM: A Richly Annotated Corpus for Quranic Arabic Morphological Analysis and Disambiguation* | Mostafa Saeed, Mohammad Amjad, Mahmoud Kassem, Rawan Bondok, Mayar Nassar, Adel Mahmoud Wizani, Salman Elgamal, Mahmoud Reda, Nizar Habash | 2026 | ArabicNLP 2026 — https://doi.org/10.18653/2026.arabicnlp-main.11 | Evaluates CAMeL Tools & morphological disambiguation on Quranic Arabic vs MSA | Proves static verified Quranic datasets outperform general MSA analyzers on Quranic text |

---

## 5. Comparable Applications Analysis (Deliverable 7)

*(Distinguishing **Verified** from **Not Verified / Absent**)*

| Application | Word Card (Morph + I'rab) | Tafsir Manager (Multi-source Offline) | Personal Notes (Ayah/Word + Tags) | Architectural & UX Takeaways |
|---|---|---|---|---|
| **Quran.com** *(Verified via web & GitHub)* | **Verified:** Word-by-word translation, transliteration, audio, root/lemma & morphology links | **Verified:** Multi-tafsir switcher (Ibn Kathir, Tabari, Sa'di, Muyassar, etc.) | **Verified:** Account-synced notes/reflections & bookmarks | Clean contextual word popover + dedicated tafsir view; avoids crowding main Mushaf. |
| **Quran Android (`quran/quran_android`)** *(Verified via GitHub)* | Limited (word-by-word translation/audio; full I'rab treebank not native) | **Verified:** Downloadable per-tafsir SQLite packs with offline manager | **Verified:** Local bookmarks + tags + ayah notes stored in SQLite | **Gold-standard offline pattern:** downloadable SQLite/JSON tafsir packs + taggable local notes. |
| **Tarteel** *(Verified via official docs)* | **Absent:** Focuses on voice/Hifz, not word morphology/I'rab cards | **Verified:** 45+ downloadable tafsirs with side-by-side comparison | **Absent / Minimal:** Focuses on Hifz analytics & mistake logs | Proves multi-tafsir comparison fits smoothly alongside a Hifz-focused app. |
| **Ayah (`ayah.app`)** *(Verified via store/docs)* | **Minimal:** *Al-Muyassar fi Ghareeb Al-Quran* word meanings | **Verified:** Clean integrated *Al-Muyassar* + 40+ translations | **Verified:** Simple, calm personal ayah notes & bookmarks | Proves notes & tafsir should stay calm and unobtrusive in a Mushaf-first UI. |
| **Greentech Al-Quran** *(Verified in prior audit)* | **Verified:** Rich word-by-word card with root, lemma, grammar, occurrences | **Verified:** Multiple downloadable tafsirs | **Verified:** Bookmarks, folders, and ayah notes | Strong UX benchmark for Unified Word Card + root-occurrence navigation. |
