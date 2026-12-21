# Phase 3 — Reverse Engineering Summary

## 1. Existing Application Reverse Engineering (`E:\zad_aldhaker`)
- **Mushaf Rendering:** `qcf_quran_lite` (604-page Madinah Mushaf in QCF glyph & color-coded Tajweed modes) + `QuranWordTokenHelper` (`lib/quran/services/quran_audio_helpers.dart`) providing Uthmani & Emlaey word tokenization.
- **Database Baseline:** `RamadanDatabase` (`lib/ramadan/services/ramadan_database.dart`, `sqflite`) upgraded safely from v3 (`quran_mistake_history`, `quran_srs_cards`) → v4 (`quran_notes`) → v5 (`quran_tafsir_packs`), using `rawDatabase` so feature stores remain modular and `< 500` lines.
- **UI & Navigation Baseline:** Calm Mushaf canvas + 4-button bottom dock (`التلاوة | المراجعة | الفهرس | الأدوات`) + right-side `MushafToolsSidebar` + floating `AyahContextMenu` + `AyahDetailsSheet`.

## 2. Comparable Applications Reverse Engineered
- **Wahy / LogicDev:** Clean calm Mushaf, contextual ayah bar, fast sheet access without cluttering the reading canvas.
- **Tarteel:** Multi-tafsir offline manager + comparative tafsir reading alongside Hifz workflows; keeps word-level study out of the way of active voice recitation.
- **Quran Android (`quran/quran_android`, GPLv3 — architecture reference only, zero code copied):** Downloadable offline tafsir packs + local SQLite bookmarks/tags/notes.
- **Quran.com (`quran/quran.com-frontend-next`) & Greentech Al-Quran:** Single contextual Unified Word Card with word audio, meaning, morphology, grammar, and root-occurrence navigation.
- **Ayah (`ayah.app`):** Minimalist personal ayah notes & calm reflection UX.
