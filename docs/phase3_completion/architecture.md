# Phase 3 — Software & Data Architecture

## 1. Module Separation (Zero Files `>= 500` Lines, Zero `part`/`part of`, Zero Firebase)
- **Models (`lib/quran/models/`):**
  - `quran_notes_models.dart` (129 lines)
  - `quran_tafsir_pack_models.dart` (196 lines)
  - `quran_linguistic_models.dart` (73 lines)
- **Services & Stores (`lib/quran/services/`):**
  - `quran_notes_store.dart` (176 lines) — SQLite CRUD + tag/text search + `notesChangedNotifier`
  - `quran_tafsir_manager_service.dart` (368 lines) — SQLite pack registry + atomic HTTPS `.json.gz` download + integrity verification + offline full-text search
  - `quran_linguistic_parser.dart` (267 lines) — Pure Dart Arabic morphology & structured I'rab verbalizer
  - `quran_linguistic_store.dart` (219 lines) — Offline 77,429-word store + deterministic coordinate mapper + `< 5 ms` root inverted index
- **UI Components (`lib/quran/widgets/`):**
  - `sheets/mushaf_note_editor_sheet.dart` (339 lines) & `sheets/mushaf_notes_browser_sheet.dart` (357 lines)
  - `sheets/mushaf_tafsir_manager_sheet.dart` (335 lines)
  - `scholarly/unified_word_card_sheet.dart` (345 lines), `scholarly/word_linguistic_sections.dart` (267 lines), `scholarly/root_occurrences_sheet.dart` (141 lines), `scholarly/word_tajweed_sheet.dart` (26-line delegating shim)

## 2. Canonical Coordinate & Alignment Layer
- Every Phase 3 entity uses `(surah, ayah, word_index)` (0-based internally; explicit 1-based mapping at `QuranLinguisticStore` boundary).
- **Zero silent `±1` guessing:** `QuranLinguisticStore.getWordAnalysis` verifies normalized Arabic skeleton match against `QuranWordTokenHelper.getReadableUthmaniWords(surah, ayah)` and isolates unverified/ambiguous words as `null`.
- **Zero Quran text duplication:** Notes and Tafsir packs store only `(surah, ayah, word_index)` references.
- **Recitation Tracking Untouched:** Zero edits to `QuranTilawaEventRouter`, `QuranTilawaSessionHandler`, `QuranVoicePageState`, or `QuranReviewController` during Phase 3.
