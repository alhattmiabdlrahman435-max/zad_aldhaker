# Phase 3 — Part 5: Functional Requirements, Non-Functional Requirements & Traceability Matrix

**Classification Legend (Strictly Separated):**
- **[AUTH]** Confirmed by authoritative source (QuranEnc, KFGQPC, QAC/MASAQ, academic literature)
- **[COMP]** Observed in a comparable application (Quran Android, Quran.com, Tarteel, Ayah, Greentech)
- **[ARCH]** Derived from existing Zad Al-Dhaker project architecture (`lib/quran/`, `RamadanDatabase` v3)
- **[PROP]** Proposed design decision
- **[OPEN]** Unresolved / requires explicit user decision before implementation

---

## 1. Functional Requirements Specification (Deliverable 8)

### 1.1 Quranic I'rab (`IR`)
- **IR-001 `[AUTH]`:** Display word-level syntactic role (*الموقع الإعرابي* — e.g., فاعل، مفعول به، مبتدأ، خبر، مضاف إليه، جار ومجرور) for any tapped Quranic word when present in the verified offline dataset.
- **IR-002 `[AUTH]`:** Display grammatical case (*الحالة الإعرابية*: مرفوع/منصوب/مجرور/مجزوم/مبني) and case sign (*علامة الإعراب*) when available, without fabricating missing fields.
- **IR-003 `[AUTH]`:** Display the governing word (*العامل* / syntactic head) and syntactic dependency relation when available in the structured treebank.
- **IR-004 `[PROP]`:** Display a clear, readable Arabic I'rab summary (*الإعراب التفصيلي*) per word and optionally per full ayah inside `AyahDetailsSheet`.
- **IR-005 `[OPEN]`:** Decide dataset sourcing strategy for I'rab (MASAQ open academic dataset vs. verified classical prose I'rab like Da'as vs. bundled lightweight subset + optional full offline download).

### 1.2 Arabic Morphology (`MR`)
- **MR-001 `[AUTH]`:** Display canonical Arabic **Root (الجذر)**, **Lemma (المدخل المعجمي)**, **Pattern/Wazn (الوزن الصرفي)**, and **Part of Speech (نوع الكلمة)** for every Quranic word.
- **MR-002 `[AUTH]`:** Display **morphological segmentation** (prefix + stem + suffix, e.g., `و + بِ + حَمْدِ + هِ`) and **morphological features** (tense, voice, person, gender, number, definiteness).
- **MR-003 `[COMP]`:** Allow tapping the **Root (الجذر)** to list all Quranic ayahs sharing the same root offline, with one-tap jump to any occurrence in the Mushaf.
- **MR-004 `[ARCH]`:** Align 0-based Mushaf word indices (`QuranWordTokenHelper`) accurately to 1-based morphological dataset word indices, including verses containing the `۞` (Hizb rub) ornament.

### 1.3 Unified Word Card (`WC`)
- **WC-001 `[COMP]`:** Replace/evolve `word_tajweed_sheet.dart` into a single **Unified Word Card** contextual bottom sheet accessible in **both QCF and Tajweed modes** (without stacking duplicate sheets).
- **WC-002 `[ARCH]`:** Preserve all existing word-level capabilities: Uthmani word display, word audio pronunciation (`QuranAudioService.playWord`), Tajweed letter rules (`getWordTajweedRules`), and Tadabbur word meaning.
- **WC-003 `[PROP]`:** Organize the Unified Word Card into clean, scannable sections (no crowded multi-row button bars): Header (Word + Surah:Ayah + Audio + Note icon), Concise Meaning & Tajweed, Morphology Card (Root/Lemma/Pattern/POS + Root Occurrences), I'rab Card, and single footer action `التفسير الكامل للآية`.
- **WC-004 `[ARCH]`:** Never open the Unified Word Card during active Review/Memorization hidden-word or mistake-correction taps (`MushafVoiceAudioCoordinator.handleWordTap` review guard preserved 100%).

### 1.4 Tafsir Manager (`TM`)
- **TM-001 `[ARCH]`:** Preserve bundled offline **Tafsir Al-Sa'di**, **Tafsir Al-Muyassar**, **Tadabbur wa 'Amal**, **Asbab al-Nuzul**, **Hadiths**, and **Saheeh International** with zero regressions.
- **TM-002 `[COMP]`:** Provide a **Tafsir Manager** sheet (accessible from `MushafToolsSidebar` and from the header of `AyahDetailsSheet`) listing bundled and optional downloadable Tafsir packs (e.g., *Ibn Kathir*, *Al-Tabari*, *Al-Qurtubi*, *Al-Baghawi*, *Al-Mukhtasar*).
- **TM-003 `[COMP]`:** Support downloading, cancelling, deleting, enabling/disabling, and reordering installed Tafsir sources for offline use, displaying exact file size, source attribution, and dataset version.
- **TM-004 `[COMP]`:** Support switching seamlessly between enabled Tafsirs inside `AyahDetailsSheet` via compact horizontal chips (and optional side-by-side/stacked comparison of 2 selected Tafsirs).
- **TM-005 `[PROP]`:** Support offline full-text search across installed Tafsirs with snippet preview and jump-to-ayah.
- **TM-006 `[AUTH]`:** Enforce QuranEnc / KFGQPC attribution rules: display source name & version number, and keep Tafsir text strictly unedited.

### 1.5 Quranic Notes (`QN`)
- **QN-001 `[COMP]`:** Allow creating, editing, and deleting personal **Ayah-level notes** (`word_index = NULL`) and **Word-level notes** (`word_index >= 0`), anchored to stable `(surah, ayah, word_index)` identifiers.
- **QN-002 `[COMP]`:** Support lightweight Arabic tags/categories (e.g., `تدبر`, `حفظ`, `فائدة`, `تجويد`, `سؤال` + custom user tags) and color/pin flags.
- **QN-003 `[ARCH]`:** Persist all notes offline in SQLite (`RamadanDatabase` v4 `quran_notes` table) with indexed lookup by `(surah, ayah)`, `tag`, and `updated_at`.
- **QN-004 `[COMP]`:** Provide a **Notes Browser** (in `QuranHubPersonalTabs` and accessible from `MushafToolsSidebar`) with search by text/tag/surah and one-tap jump to the anchored ayah/word in the Mushaf.
- **QN-005 `[ARCH]`:** Display a subtle, non-intrusive badge/indicator in `AyahContextMenu` (and optionally Surah list/Ayah sheet) when an ayah has saved notes, without cluttering the Mushaf page canvas.
- **QN-006 `[ARCH]`:** Include `quran_notes` in the existing offline JSON backup & restore flow (`RamadanDatabase`).

---

## 2. Non-Functional Requirements Specification (Deliverable 9)

| ID | Category | Requirement | Target / Verification |
|---|---|---|---|
| **NFR-001** | Performance | Unified Word Card opens & renders cached/SQLite morphology + I'rab without UI jank | `< 50 ms` lookup from SQLite/in-memory cache |
| **NFR-002** | Offline First | Core features (Notes, bundled Tafsirs, installed Morphology/I'rab/Tafsir packs) work 100% offline | Airplane-mode acceptance test |
| **NFR-003** | Data Accuracy | Zero alteration to Uthmani Quran text or attributed Tafsir text; missing I'rab/Morph fields show graceful empty state (never hallucinated) | Checksum/schema validation & unit tests |
| **NFR-004** | Usability | Zero crowding on Mushaf canvas; max 1 tap from Word/Ayah to Card/Note; max 2 taps to switch Tafsir | UI hierarchy audit |
| **NFR-005** | Accessibility | Minimum `48x48dp` touch targets for primary actions, WCAG AA contrast across all 4 `MushafPaperTheme` modes | Theme visual audit |
| **NFR-006** | RTL & Localization | Strict Arabic RTL layout (`TextDirection.rtl`), Arabic-Indic digits (`toArabicIndicDigits`), Cairo font + Uthmani Hafs word rendering | Widget RTL tests |
| **NFR-007** | Storage Footprint | Core APK growth kept minimal (`<= 8 MB` compressed for bundled linguistic data); large classical Tafsirs downloaded on demand | Build size check + pack size display |
| **NFR-008** | Search Performance | Full-text search over `quran_notes`, roots, and installed Tafsirs returns results without blocking UI thread | `< 150 ms` via SQLite indexed/FTS queries |
| **NFR-009** | Maintainability | Every file under `lib/quran/` strictly `< 500` lines; **zero** `part` / `part of`; no Firebase; no modifications to recitation tracking or RC-3 | Automated line-count & `flutter analyze` gate |
| **NFR-010** | Data Provenance | Every Tafsir, Morphology, and I'rab pack stores `source_name`, `source_url`, `version`, and `license_id` in SQLite metadata | Schema & UI attribution check |
| **NFR-011** | Licensing Compliance | Zero GPL copyleft code or unverified GPL datasets copied into a proprietary app without explicit legal resolution | Licensing gate prior to Phase 3 coding |
| **NFR-012** | Migration Safety | `RamadanDatabase` v3 → v4 migration is non-destructive, idempotent (`CREATE TABLE IF NOT EXISTS`), and preserves all existing v1–v3 data | Automated `sqflite_common_ffi` v3→v4 migration test |

---

## 3. Requirements Traceability Matrix (Deliverable 10)

| Req ID | Class | User Need | Research Source / App | Existing Component | Proposed Component | Acceptance Criteria | Verification |
|---|---|---|---|---|---|---|---|
| **IR-001..004** | `[AUTH]`/`[PROP]` | Understand word grammar & syntax in Arabic | MASAQ / QAC (Dukes & Habash 2010) | `word_tajweed_sheet.dart` | `QuranLinguisticStore` + `WordIrabSection` | Shows role, case, governor & Arabic summary for tapped word | Unit + Widget tests |
| **MR-001..004** | `[AUTH]`/`[COMP]` | Study root, lemma, pattern, POS & related ayahs | QAC / MAQAM (2026) / Greentech | `QuranWordTokenHelper` | `QuranLinguisticStore` + `WordMorphologySection` | Accurate 0↔1-based word alignment incl. `۞`; root search jumps to ayah | Unit tests on Surah 1, 2, 114 & `۞` |
| **WC-001..004** | `[COMP]`/`[ARCH]` | One clean sheet per word instead of fragmented dialogs | Quran.com / Greentech | `word_tajweed_sheet.dart`, `mushaf_voice_audio_coordinator.dart` | `UnifiedWordCardSheet` | Works in QCF & Tajweed; never interrupts Review Mode | Widget + Review regression tests |
| **TM-001..006** | `[COMP]`/`[AUTH]` | Switch, download, manage & search multiple Tafsirs offline | Quran Android / Tarteel / QuranEnc | `quran_tafsir_service.dart`, `ayah_details_sheet.dart` | `QuranTafsirManagerService` + `MushafTafsirManagerSheet` | Bundled Sa'di/Muyassar intact; download/delete/reorder/switch work offline | SQLite + offline + widget tests |
| **QN-001..006** | `[COMP]`/`[ARCH]` | Save searchable personal reflections on ayahs & words | Ayah / Quran Android | `QuranStorageService`, `RamadanDatabase` | `QuranNotesStore` + `MushafNoteEditorSheet` + Hub tab | CRUD, tags, search, jump-to-ayah, backup/restore survive app restart | SQLite persistence & widget tests |
