# Phase 3 — Governance: Licensing, Risks, Implementation Roadmap & Acceptance Criteria

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)

---

## 1. Security, Licensing & Attribution Assessment (Deliverable 14)

### 1.1 Critical Licensing Matrix (Mandatory Pre-Implementation Gate)

| Resource | License / Terms | Risk Level | Required Action for Zad Al-Dhaker |
|---|---|---|---|
| **Quranic Arabic Corpus (QAC v0.4)** | **GNU GPL** | **HIGH (Copyleft)** | **Do NOT bundle QAC verbatim** if Zad Al-Dhaker is distributed as a closed-source/proprietary app without GPL compliance. Either (a) use a permissively licensed academic dataset (e.g., MASAQ if CC BY / CC BY-NC compatible), OR (b) obtain explicit permission / publish the linguistic module under compatible open terms. |
| **MASAQ Dataset (Mendeley Data)** | Academic Open Data (verify exact CC license version on download page) | **MEDIUM** | Verify exact Mendeley Data license (e.g., CC BY 4.0 vs CC BY-NC 4.0) before bundling; preserve full academic citation in app "المصادر والتراخيص" screen. |
| **QuranEnc (Tafsir & Translations)** | Free republication with mandatory conditions | **LOW (if compliant)** | Must: (1) keep texts **100% unedited**, (2) credit **QuranEnc.com**, (3) display **version number**, (4) **zero inappropriate ads** near Quran/Tafsir text. |
| **KFGQPC (*Al-Muyassar* & Hafs script)** | Official state publication | **LOW (if compliant)** | Preserve exact Uthmani orthography & diacritics; attribute to King Fahd Glorious Quran Printing Complex. |
| **`quran/quran_android`** | **GPLv3** | **HIGH** | **Do NOT copy code.** Use strictly as architectural/UX inspiration. |
| **`spa5k/tafsir_api`** | **MIT** (tooling) / classical public-domain texts | **MEDIUM** | MIT covers repo tooling; classical Arabic tafsirs (Ibn Kathir, Tabari, Qurtubi, Baghawi) are historical public-domain works, **but** modern digitized editions must be checked for accuracy (editorial errors / missing ayahs) and publisher rights before inclusion. |

### 1.2 Security & Data Integrity Controls
- **No Firebase / No Cloud PII:** All personal notes (`quran_notes`) stay strictly local in `ramadan_local.db` (zero telemetry, zero external auth).
- **Safe Downloads for Optional Packs:** Download optional Tafsir/Linguistic packs strictly over **HTTPS**, verify SHA-256 checksum & JSON/SQLite schema before activating, write to a `.tmp` file and atomically rename on completion to prevent corrupted partial packs.
- **No Unverified Linguistic Scraping:** Never bundle unverified GitHub dumps without programmatic validation against all 6,236 canonical `(surah, ayah)` keys and Uthmani word counts.

---

## 2. Technical Risks & Unresolved Questions (Deliverable 15)

### 2.1 Technical Risks
1. **Rasm Uthmani Word-Index Drift (`۞` & Compound Words):** QCF glyph tokenization (`qcf_quran_lite`) vs Uthmani text vs external corpora (MASAQ/QAC) can differ by `±1` token on verses with `۞` or split particles (`يَـٰٓأَيُّهَا`, `وَمَالِ`). *Mitigation:* Build a deterministic alignment verifier tested across all 6,236 ayahs during dataset preprocessing.
2. **APK Size Bloat:** Bundling full classical Tafsirs (Tabari ~35 MB, Qurtubi ~25 MB, Ibn Kathir ~18 MB) inside the APK would blow up APK size. *Mitigation:* Keep Al-Sa'di + Al-Muyassar bundled (~3 MB) and deliver extra Tafsirs as on-demand offline packs.
3. **500-Line File Limit Pressure:** `quran_review_controller.dart` (493 lines) and `quran_voice_page_state.dart` (494 lines) are near 500 lines. *Mitigation:* Phase 3 MUST live in **new, dedicated modular files** (`quran_notes_store.dart`, `quran_tafsir_manager_service.dart`, `quran_linguistic_store.dart`, `unified_word_card_sheet.dart`, etc.) — never bloating existing files!

### 2.2 Unresolved Questions Requiring User Decision (`[OPEN]`)
1. **Q1 (Linguistic Dataset Delivery):** Should the Morphology + I'rab SQLite pack (`~3 MB` compressed) be **bundled offline inside the APK** (instant offline availability, +3 MB APK) OR **downloaded on first use** from a static HTTPS host?
2. **Q2 (Word Tap Behavior in QCF Mode):** When tapping a word in standard QCF Mushaf mode (`!isTajweed`), should it:
   - *(Option A — Recommended)* Show `AyahContextMenu` with a prominent **`بطاقة الكلمة`** button (keeps ayah playback/bookmark 1 tap away), OR
   - *(Option B)* Open `UnifiedWordCardSheet` directly on every word tap?
3. **Q3 (Tafsir Pack Hosting Source):** Which verified source should power optional downloadable Tafsirs (`QuranEnc` official API for *Al-Mukhtasar* / *Al-Muyassar* + verified classical JSON packs for *Ibn Kathir*, *Tabari*, *Qurtubi*, *Baghawi*)?
4. **Q4 (I'rab & Morphology License Choice):** Confirm preference for **MASAQ** (subject to verifying its Mendeley CC license) vs. **QAC** (requires GPL compliance if redistributed).

---

## 3. Prioritized Implementation Roadmap (Deliverable 16)

*(Zero modifications to recitation tracking engine; zero RC-3 work; zero Firebase; every file `< 500` lines; zero `part`/`part of`)*

| Stage | Scope | New / Extended Modular Files (All `< 500` lines) | Dependency |
|---|---|---|---|
| **Stage 3.1 — Quranic Notes (`QN`)** | `RamadanDatabase` v3→v4 (`quran_notes`), `QuranNotesStore`, `MushafNoteEditorSheet`, Notes Browser in `QuranHubPersonalTabs` & Sidebar, subtle badge in `AyahContextMenu`, JSON backup/restore integration | `quran_notes_models.dart`, `quran_notes_store.dart`, `mushaf_note_editor_sheet.dart`, `mushaf_notes_browser_sheet.dart` | None (100% local, zero external dataset risk) |
| **Stage 3.2 — Tafsir Manager (`TM`)** | `quran_tafsir_packs` table, `QuranTafsirManagerService`, `MushafTafsirManagerSheet`, horizontal Tafsir switcher chips inside `AyahDetailsSheet`, offline search across installed Tafsirs, attribution/version UI | `quran_tafsir_pack_models.dart`, `quran_tafsir_manager_service.dart`, `mushaf_tafsir_manager_sheet.dart` | User decision Q3 |
| **Stage 3.3 — Morphology & I'rab Data Layer (`MR` + `IR`)** | Preprocessing & verification pipeline producing `quran_linguistic.db`, `QuranLinguisticStore` (read-only SQLite + `(surah, ayah, word_index)` alignment + root search) | `quran_linguistic_models.dart`, `quran_linguistic_store.dart` | User decisions Q1 & Q4 |
| **Stage 3.4 — Unified Word Card (`WC`)** | Evolve `word_tajweed_sheet.dart` into `UnifiedWordCardSheet` (Meaning/Tajweed + Morphology + Root Occurrences + I'rab + Audio + Word Note + Full Ayah link) | `unified_word_card_sheet.dart`, `word_morphology_irab_sections.dart`, `root_occurrences_sheet.dart` | Stages 3.1 & 3.3 + Q2 |

---

## 4. Test & Acceptance Criteria (Deliverable 17)

1. **SQLite Migration & Persistence Tests (`sqflite_common_ffi`):**
   - `RamadanDatabase` v3 → v4 upgrades cleanly without losing `quran_mistake_history`, `quran_srs_cards`, or Ramadan tables.
   - `QuranNotesStore` CRUD (ayah-level & word-level), tag filtering, text search, pin ordering, and persistence across DB reopen.
   - `QuranTafsirManagerService` pack registration, enable/disable, reorder, atomic install/uninstall, and bundled Sa'di/Muyassar non-regression.
2. **Linguistic Alignment & Accuracy Tests:**
   - Word-index mapping verified on Surah 1 (Al-Fatiha), Surah 2, Surah 114, and `۞` (Hizb rub) verses.
   - Graceful fallback when optional I'rab/Morphology fields are absent (zero crash, zero fabricated text).
   - Root search returns accurate `(surah, ayah)` matches in `< 150 ms`.
3. **Widget & RTL UX Tests:**
   - `UnifiedWordCardSheet` renders cleanly in RTL across light & dark `MushafPaperTheme` modes with all 3 sections (`المعنى والتجويد`, `الصرف`, `الإعراب`).
   - Review Mode regression test: tapping hidden words or red mistakes in Review Mode STILL reveals/corrects words without opening the Word Card.
   - All existing 59 Quran tracking & review tests continue passing 100%.
4. **Governance Gate:**
   - `flutter analyze`: `No issues found!`.
   - Zero files `>= 500` lines under `lib/quran/`, zero `part` / `part of`, zero Firebase dependencies.
