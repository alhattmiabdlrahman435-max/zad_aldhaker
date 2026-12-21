# Phase 3 — Data Sources & Licensing Compliance

1. **Bundled Offline Morphology & I'rab (`assets/quran/quran_morphology.tsv.gz`, 933.6 KB):**
   - **Source:** Quranic Arabic Corpus v0.4 (Kais Dukes, University of Leeds) via `mustafa0x/quran-morphology` Arabic script conversion.
   - **License:** **GNU GPL**.
   - **Attribution:** Displayed inside `WordMorphologySection` and `WordIrabSection`.
   - **Compliance Note:** If Zad Al-Dhaker is distributed as a closed-source/proprietary binary publicly, this GPL dataset MUST either be accompanied by GPL-compliant distribution terms OR replaced with a verified CC-BY linguistic dataset (e.g., MASAQ once exact CC terms are confirmed on Mendeley Data).
2. **Bundled Tafsirs (`saadi`, `muyassar`):**
   - Already present in app (`tafsir_saadi.json.gz` + `quran_with_tafsir` KFGQPC *Al-Muyassar*). Text preserved verbatim with source & version attribution.
3. **Optional Downloadable Tafsir Packs:**
   - `arabic_mokhtasar`: Fetched from **QuranEnc.com** official API v1. Complies with QuranEnc terms (unedited text, explicit `QuranEnc.com` attribution, version display, no inappropriate ads).
   - `ar-tafsir-ibn-kathir`, `ar-tafsir-al-tabari`, `ar-tafseer-al-qurtubi`, `ar-tafsir-al-baghawi`: Fetched on demand from `spa5k/tafsir_api` (MIT tooling / classical public-domain works) with post-download integrity verification (`verifyPackMapIntegrity`).
4. **Personal Notes (`quran_notes`):**
   - 100% user-owned local SQLite data inside `ramadan_local.db`, included in local JSON backup/restore (`exportBackupJson`). Zero cloud sync, zero Firebase.
