# Phase 3 — Part 1: Existing Application Reverse Engineering & Feature Inventory

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)  
**Audit Date:** 2026-12-15  
**Scope:** Read-only reverse engineering of `lib/quran/`, `lib/ramadan/services/ramadan_database.dart`, `assets/quran/`, and `pubspec.yaml`.

---

## 1. Repository & Architecture Discovery (Deliverable 1)

### 1.1 Module Topology & File Health
- `lib/quran/` contains **65 Dart files** organized cleanly into `models/` (5), `screens/` (5), `services/` (21), `state/` (3), and `widgets/` (31 across `audio/`, `navigation/`, `reader/`, `scholarly/`, `sheets/`).
- **Strict architectural compliance verified:** Every file under `lib/quran/` is `< 500` lines (largest: `quran_audio_service.dart` at 499 lines, `mushaf_smart_quiz_sheet.dart` at 499 lines, `quran_tilawa_event_router.dart` at 497 lines) and uses **zero** `part` or `part of` directives.
- **State management:** Lightweight `ChangeNotifier` + `ValueNotifier` singletons/controllers (`MushafReaderController`, `QuranReviewController`, `QuranAudioService`, `QuranVoiceRecitationService`, `MushafVoiceAudioCoordinator`). No Provider/Riverpod/Bloc overhead and **no Firebase**.
- **Localization & RTL:** Arabic-first RTL (`Directionality(textDirection: TextDirection.rtl)` across sheets/menus), Cairo font family, Arabic-Indic numerals (`toArabicIndicDigits`), English translation toggle in Ayah Details (`Saheeh International` via `quran_with_tafsir`).

### 1.2 Quran Text, Rendering & Word Identification
- **Mushaf Rendering:** `qcf_quran_lite: ^0.0.6` renders the 604-page Madinah Mushaf in QCF glyph mode or color-coded Tajweed mode (`mushaf_page_canvas.dart`, `mushaf_surah_list_canvas.dart`).
- **Word Tokenization & Stable Keys:** `QuranWordTokenHelper` (`lib/quran/services/quran_audio_helpers.dart`) maps `(surah, ayah, wordIndex)` (0-based `wordIndex` for UI/DB, 1-based for Tilawa/QAC external datasets) across QCF glyph mode, Uthmani readable text, and Emlaey text, handling `۞` (Hizb rub) token offset alignment (`word_tajweed_sheet.dart:31-37`).
- **Canonical Quran Coordinates already used across the codebase:**
  - Ayah key: `(surah: int 1..114, ayah: int 1..286)` / `'$surah:$ayah'`
  - Word key: `(surah, ayah, wordIndex)` / `'$surah:$ayah:$wordIndex'` (0-based)
  - Page key: `page_number` (`1..604`, derived via `getPageNumber(surah, ayah)`).

### 1.3 Persistence, Offline Assets & Database (`RamadanDatabase` v3)
- **SQLite Database:** `lib/ramadan/services/ramadan_database.dart` (`ramadan_local.db`, **version 3**, `sqflite: ^2.4.2`).
  - Exposes `Database get rawDatabase` (`ramadan_database.dart:20`) specifically for modular feature stores (e.g., `QuranHifzAnalyticsStore`) without bloating `RamadanDatabase`.
  - Existing Quran-specific SQLite tables (v3):
    1. `quran_mistake_history` (`surah`, `ayah`, `word_index`, `page_number`, `location_key`, `error_type`, `expected_text`, `spoken_text`, `error_title`, `confidence`, `timestamp`)
    2. `quran_srs_cards` (`card_key`, `card_type`, `page_number`, `surah`, `ayah`, `repetition`, `interval_days`, `ease_factor`, `lapse_count`, `last_accuracy_pct`, `next_review_at`, etc.)
  - Existing non-Quran note table (reference pattern): `ramadan_notes` (`id`, `ramadan_year`, `day_number`, `title`, `details`, `created_at`).
  - Key-value persistence (`ramadan_settings` + `SharedPreferences` fallback) via `QuranStorageService` (`lib/quran/services/quran_storage_service.dart`): stores `quran_reader_settings_v1`, `quran_bookmarks_v1`, `quran_page_mastery_v1`, `quran_onboarding_seen_v1`.
  - Backup metadata table (`ramadan_backup_metadata`) supports JSON export/import of settings/records.
- **Bundled Offline Assets (`assets/quran/`, total ~3.08 MB gzipped):**
  - `tafsir_saadi.json.gz` (1,577.5 KB) — Tafsir Al-Sa'di (`تيسير الكريم الرحمن`)
  - `tadabbur_wa_amal.json.gz` (1,099.3 KB) — *Al-Quran Tadabbur wa 'Amal* (stops, directives, actions, word meanings)
  - `hadith_per_ayah.json.gz` (303.5 KB) — Verified Prophetic Hadiths linked to ayahs
  - `asbab_al_nuzul.json.gz` (101.2 KB) — Authentic Asbab al-Nuzul
  - Plus `quran_with_tafsir: ^1.0.1` package providing offline **Tafsir Al-Muyassar**, **Saheeh International** English translation, Arabic ayah text, and Sajda metadata.

---

## 2. Existing Feature Inventory (Deliverable 2)

| Feature | Existing Implementation | Current Capability | Missing Requirements (Phase 3 Gaps) | Relevant Files |
|---|---|---|---|---|
| **Mushaf Reader & Navigation** | `MushafReaderScreen` + `MushafReaderController` + 4-button `MushafBottomDock` + right-side `MushafToolsSidebar` | 604-page Madinah Mushaf, Surah list mode, Quick Jump (3-wheel / index tabs), Auto Scroll, themes, full screen | Needs entry points in Sidebar/Hub for **Tafsir Manager** and **Quranic Notes** without crowding the main reading canvas | `mushaf_reader_screen.dart`, `mushaf_reader_controller.dart`, `mushaf_bottom_dock.dart`, `mushaf_tools_sidebar.dart` |
| **Word Tap & Word Sheet** | `MushafVoiceAudioCoordinator.handleWordTap` → `showWordTajweedSheet` | Plays word audio (`playWord`), shows Tajweed letter rules (`getWordTajweedRules`), lists ayah-level `wordMeanings` from Tadabbur, links to full Ayah sheet. **Note:** Only opens automatically when `_settings.isTajweed == true` (`mushaf_voice_audio_coordinator.dart:487`)! | Not a unified Word Card; does not open in QCF mode; lacks **I'rab**, **Morphology (root/lemma/pattern/POS)**, **word-level note**, and **related occurrences** | `mushaf_voice_audio_coordinator.dart`, `word_tajweed_sheet.dart`, `quran_audio_word_player.dart` |
| **Ayah Context Menu** | `AyahContextMenu` (floating 2x3 RTL grid on ayah selection) | 6 actions: `تشغيل`, `التفسير`, `التجويد`, `علامة`, `غريب ومتشابهات`, `نسخ` (+ cumulative append copy) | No direct **"إضافة ملاحظة" (Add Note)** action or quick switch to Unified Word Card | `ayah_context_menu.dart` |
| **Tafsir & Scholarly Sheet** | `QuranTafsirService` + `showAyahDetailsSheet` (`ayah_details_sheet.dart`, `ayah_details_tabs.dart`) | 4 tabs: `التفسير` (hardcoded Al-Sa'di + Al-Muyassar + English toggle), `تدبر وعمل`, `النزول والحديث`, `التجويد`. Fully offline via bundled `.json.gz` + `quran_with_tafsir` | **No Tafsir Manager**: cannot download, enable/disable, reorder, switch, compare, or search across additional classical/contemporary tafsirs (Ibn Kathir, Tabari, Qurtubi, Baghawy, etc.); no version/attribution catalog | `quran_tafsir_service.dart`, `ayah_details_sheet.dart`, `ayah_details_tabs.dart`, `ayah_scholar_cards.dart` |
| **Gharib & Mutashabihat** | `MushafGharibMutashabihatSheet` + `QuranMutashabihatService` | Displays Tadabbur word meanings & offline textual similarity across ayahs | No morphological root-based search or syntactic comparison | `mushaf_gharib_mutashabihat_sheet.dart`, `quran_similarity_service.dart` |
| **Quranic I'rab (الإعراب)** | **None** | Not implemented | Full word-level & ayah-level grammatical analysis dataset, offline storage, parser/model, and UI presentation inside Unified Word Card & Ayah Details | — |
| **Arabic Morphology (الصرف)** | **None** | Not implemented | Quranic morphological database (root, lemma, pattern/wazn, POS, segmentation, morphological features) + root-based related ayahs lookup | — |
| **Quranic Notes (الملاحظات)** | **None** (only `QuranBookmark` JSON list in `ramadan_settings` + unrelated `ramadan_notes` table) | Users can bookmark an ayah (`surah`, `ayah`, `page`, `excerpt`, `createdAt`) in `QuranStorageService` | No personal ayah-level or word-level notes, tags/categories, full-text search, edit/delete, SQLite persistence, or backup/restore integration | `quran_storage_service.dart`, `quran_models.dart`, `quran_hub_personal_tabs.dart` |
| **Search** | `quran_hub_personal_tabs.dart` (text search over Quran ayahs) + offline voice search (`Tilawa.startFreeRecitation`) | Searches Quran Arabic text & Surah names | Cannot search inside **Tafsirs**, **Notes**, or by **Arabic Root (الجذر)** | `quran_hub_personal_tabs.dart`, `quran_hub_index_tabs.dart` |

---

## 3. Reverse-Engineered Existing User Workflows

1. **Selecting a Quranic Word (`mushaf_reader_screen.dart:308` → `mushaf_voice_audio_coordinator.dart:401-490`):**
   - If Review Mode is active and the word is a mistake or hidden → taps reveal/play word and sync cursor (no sheet opens).
   - If normal reading mode → triggers light haptic → `controller.selectAyah(surah, ayah, wordIndex: wordIndex)` (which displays floating `AyahContextMenu`) → optionally plays word audio if `playWordOnTap` is enabled → **only if `_settings.isTajweed == true`**, immediately opens `showWordTajweedSheet`.
   - *Architectural Constraint:* In QCF Mushaf mode (`!isTajweed`), tapping a word selects the ayah and shows `AyahContextMenu`, never opening the word sheet directly. Phase 3 must harmonize this cleanly (e.g., offering **"بطاقة الكلمة"** from `AyahContextMenu` OR opening the compact Unified Word Card directly on word tap while keeping ayah actions reachable without double-sheet stacking).
2. **Opening Word Information (`word_tajweed_sheet.dart:12-285`):**
   - Modal bottom sheet (`maxHeight: 0.76`) showing Uthmani word (`30sp`), Surah/Ayah header, `نطق الكلمة` button, Tajweed letter rules list, and ayah-level Tadabbur word meanings, plus a footer button `فتح التفسير الكامل للآية`.
3. **Accessing Tafsir (`ayah_context_menu.dart` → `mushaf_sheet_launchers.dart:108` → `ayah_details_sheet.dart:16`):**
   - Tapping `التفسير` opens `DraggableScrollableSheet` (`0.78..0.95`) with 4 tabs (`التفسير`, `تدبر وعمل`, `النزول والحديث`, `التجويد`). Loads `AyahScholarlyBundle` synchronously if `QuranTafsirService.isLoaded` or asynchronously on first open.
4. **Navigating Between Ayahs & Pages:**
   - Horizontal RTL `PageView` across 604 pages (`mushaf_page_canvas.dart`), `MushafQuickJumpSheet` (Surah/Juz/Page), and `MushafSurahListCanvas` for continuous Surah scrolling.
5. **Saving & Accessing Bookmarks (Current Closest Pattern to Notes):**
   - Toggled from `AyahContextMenu` (`علامة`) or `AyahDetailsSheet` header → persisted via `QuranStorageService.toggleBookmark` in `ramadan_settings` (`quran_bookmarks_v1`) → browsed in `QuranHubPersonalTabs` (`المفضلة والعلامات`). No note body, tags, or word-level anchor exists yet.
