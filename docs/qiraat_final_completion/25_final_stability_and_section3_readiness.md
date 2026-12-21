# Task 25 — Final Stability Audit, Gap Closure & Ali Al-Nahhas (Section 3) Readiness Report

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)  
**Branch:** `phase1-ui-redesign`  
**Date:** 2026-12-18  
**Device Verified:** Samsung Galaxy S24 Ultra (`SM_S928B`, ADB `R5CWC4KJJ2F`, 1440×3120)  
**Scope:** Evidence-based stability audit of Sections 1 & 2, regression & governance verification, technical & legal evaluation of the supplied `Qaloon_Delivery` package, and architectural readiness blueprint for Section 3. **No Section 3 implementation was started.**

---

## Executive Status Summary

| Workstream | Status | Freeze / Go Decision |
|---|---|---|
| **Section 1 — Complete Quranic Riwayat** | `STABLE_WITH_DOCUMENTED_LIMITATIONS` | **Ready to Freeze** |
| **Section 2 — Interactive Ten Qira'at** | `STABLE_WITH_DOCUMENTED_LIMITATIONS` | **Ready to Freeze** |
| **Section 3 — Qaloon Delivery / Ali Al-Nahhas Mushafs** | `BLOCKED_BY_LICENSE` + `NEEDS_HUMAN_REVIEW` | **Do NOT Integrate Yet** |

---

## Section A — Section 1 Final Stability Audit (Complete Quranic Riwayat)

### A.1 Eight Complete Text Riwayat Verification

All 8 complete-text Riwayat (Hafs + 7 downloaded Quranpedia official dumps) were re-verified against the current codebase, automated test suite (`test/quran_riwayah_mushaf_test.dart`, `test/quran_riwayah_review_modes_test.dart`, `test/quran_riwayah_svg_and_tasmee_test.dart`), and prior Galaxy S24 Ultra field verification (`18_review_modes_and_ayah_visibility_verification.md`, `19_all_riwayat_field_test_matrix.md`, `20_remaining_field_tests_closure.md`):

| # | Riwayah | Text Source | Ayahs | Pages | Font / Visual Mode | 6 Review Modes | Audio Source & Reciter | Known Limitations |
|---|---|---|---|---|---|---|---|---|
| 1 | **حفص عن عاصم** | Bundled QCF + Uthmani | 6,236 | 604 | Native QCF Mushaf | Full (Tilawa + 6 modes) | Multiple verified reciters | Protected baseline; untouched |
| 2 | **ورش عن نافع** | Quranpedia dump | 6,214 | 604 | Dedicated TTF + Official SVG | Verified (S24 Ultra) | Quranpedia (`rec/258`) | Live human mic recitation pending human reciter |
| 3 | **قالون عن نافع** | Quranpedia dump | 6,214 | 604 | Dedicated TTF + Official SVG | Verified (S24 Ultra) | Quranpedia (`rec/257`) | Live human mic recitation pending human reciter |
| 4 | **شعبة عن عاصم** | Quranpedia dump | 6,236 | 604 | Dedicated TTF + Official SVG | Verified (S24 Ultra) | Quranpedia (`rec/278`, ID3: عبد الرشيد صوفي) | Live human mic recitation pending human reciter |
| 5 | **الدوري عن أبي عمرو** | Quranpedia dump | 6,204 | 604 | Dedicated TTF + Official SVG | Verified (S24 Ultra) | Quranpedia (`rec/270`) | Live human mic recitation pending human reciter |
| 6 | **السوسي عن أبي عمرو** | Quranpedia dump | 6,204 | 604 | Dedicated TTF + Official SVG | Verified (S24 Ultra) | Quranpedia (`rec/271`) | Live human mic recitation pending human reciter |
| 7 | **البزي عن ابن كثير** | Quranpedia dump | 6,210 | 604 | Dedicated TTF + Official SVG | Verified (S24 Ultra) | Quranpedia (`rec/268`) | **`064001.mp3` missing on server (HTTP 404)**; live human mic pending |
| 8 | **قنبل عن ابن كثير** | Quranpedia dump | 6,210 | 604 | Dedicated TTF + Official SVG | Verified (S24 Ultra) | Quranpedia (`rec/269`, ID3: محمد عبد الحكيم سعيد العبدالله) | Live human mic recitation pending human reciter |

### A.2 Twelve Remaining Rawis (Honest Status)

For the 12 Rawis without complete verified Quranic text dumps (`هشام`, `ابن ذكوان`, `خلف عن حمزة`, `خلاد`, `أبو الحارث`, `الدوري عن الكسائي`, `ابن وردان`, `ابن جماز`, `رويس`, `روح`, `إسحاق`, `إدريس`):
- **Text Status:** Explicitly labeled as unavailable (`MISSING_TEXT`) — no fabricated text, no Hafs-patching workaround.
- **Audio & Qira'at Spots:** Integrated in Section 2 (`QuranQiraatStore` + `QuranRawiAudioCatalog` + `QuranQiraatAudioService`) with honest shared-recording disclosures where Quranpedia uses paired recitations (as audited in Report 23).

### A.3 Missing Al-Bazzi Audio (`rec/268/064001.mp3`) Check

- **Live HTTP HEAD check executed (2026-12-18):**
  - `https://files.quranpedia.net/recitations/268/064001.mp3` → **`HTTP 404 (Not Found)`**.
- **Alternative Search Assessment:**
  - Public sources (e.g., `mp3quran.net`) provide full-surah recordings (`064.mp3`), not verified ayah-by-ayah `064001.mp3` files matching Quranpedia's reciter/segmentation.
  - Substituting `rec/269/064001.mp3` (Qunbul) is **strictly rejected** because substituting another Rawi violates scientific and Riwayah integrity.
- **Conclusion:** Recorded as a documented **external server blocker (`EXTERNAL_SOURCE_404`)**. The app handles missing audio gracefully without crashing.

**Section 1 Verdict:** `STABLE_WITH_DOCUMENTED_LIMITATIONS` — Ready to freeze.

---

## Section B — Section 2 Final Stability Audit (Interactive Ten Qira'at)

### B.1 Codebase & Automated Test Verification

Verified components:
- `lib/quran/widgets/sheets/mushaf_qiraat_sheet.dart`: Qari filter chips (`كل القراء` + 10 Qaris), filtered Rawi chips (20 Rawis), difference-highlight toggle, page-level spots list, and segmented toggle to Two-Rawi comparison.
- `lib/quran/widgets/sheets/mushaf_qiraat_compare_view.dart`: Side-by-side verified Two-Rawi comparison with independent Rawi 1 / Rawi 2 dropdowns and audio playback controls.
- `lib/quran/services/quran_qiraat_audio_service.dart`: On-demand offline audio caching with deterministic shared filenames and deduplication.
- `lib/quran/widgets/reader/mushaf_riwayah_text_widgets.dart`: Verified Qira'at word highlighting without mutating Quranic text.

### B.2 Live Real-Device Visual Verification (Samsung Galaxy S24 Ultra)

Captured live on Galaxy S24 Ultra (`R5CWC4KJJ2F`, 1440×3120, Surah Al-Imran Page 50):
1. **Mushaf Difference Highlights (`t25_mushaf_clean.png`):** Verified purple Qira'at highlights (`الكتاب`, `بالحق`, `للناس`, `الناس`, `الم`, `الله`) render cleanly with zero distortion to Uthmani script or Tajweed coloring.
2. **Interactive Ten Qira'at Sheet (`t25_qiraat_sheet.png`):** Verified RTL layout, zero overflow, segmented tabs (`مواضع الخلاف` | `مقارنة راويين`), `تمييز مواضع القراءات في المصحف` switch, Qari filter chips (`كل القراء`, `نافع ✓`, `ابن كثير`, `أبو عمرو`, `ابن عامر`), filtered Rawi chips (`قالون (نافع)`, `ورش (نافع) ✓`), and `مواضع الصفحة ٥٠ (٤ آيات)`.
3. **Two-Rawi Comparison View (`t25_qiraat_compare.png`):** Verified clean RTL dropdowns (`الراوي الأول: حفص` | `الراوي الثاني: ورش`), zero text clipping or overflow, and clean empty-state messaging when no difference exists for the selected ayah.
4. **Page Spots Navigation (`t25_qiraat_spots.png` → `t25_qiraat_ayah3_spots.png`):** Verified tapping `سورة آل عمران • الآية ٣ (٢ مواضع)` navigates accurately to Ayah 3 on the Mushaf page and highlights it.

**Section 2 Verdict:** `STABLE_WITH_DOCUMENTED_LIMITATIONS` — Ready to freeze.

---

## Section C — Automated Quality, Governance & Regression Gate

### C.1 Static Analysis (`flutter analyze`)
- **`lib/quran/`:** **0 issues** (0 errors, 0 warnings, 0 infos).
- **Full Repository (`flutter analyze`):** **0 errors, 0 warnings**, and **1 pre-existing info** in a Phase 3 test file:
  - `test/quran_phase_c_classical_irab_test.dart:7:8` — `unnecessary_import` of `quran_tafsir_catalog.dart`.

### C.2 Automated Test Results (`flutter test`)
- **Core Section 1 & 2 + Hifz/Review/Audio Suite (6 test files):** **`49 / 49` PASSED** (`0` failures).
  - `test/quran_task24_closure_test.dart`
  - `test/quran_riwayah_review_modes_test.dart`
  - `test/quran_riwayah_mushaf_test.dart`
  - `test/quran_phase4_qiraat_test.dart`
  - `test/quran_phase2_features_test.dart`
  - `test/quran_audio_review_test.dart`
- **Full Repository (`flutter test -r compact`):** **`168 / 172` PASSED**, **4 pre-existing failures strictly outside Sections 1 & 2**:
  1. `test/qibla_quran_test.dart` — `PrayerMonitorScreen opens executive printable report sheet with 7d/30d/90d` (Prayer module).
  2. `test/quran_phase3_alignment_verification_test.dart` — `Section 3.2: Tafsir pack integrity verifier rejects truncated/corrupt packs` (Phase 3 Tafsir test).
  3. `test/ramadan_acceptance_test.dart` — `DhulHijjahDashboardScreen and YearRoundDashboardScreen render cleanly` (Ramadan module).
  4. `test/widget_test.dart` — `MuslimAdhkarApp renders HomeScreen, floating tab bar with Ramadan, and normalized search` (HomeScreen widget test).

### C.3 Governance & Safety Checks
- **Dart files ≥ 500 lines in `lib/quran/`:** `OVER_500 = 0` ✅
- **`part` / `part of` directives in `lib/quran/`:** `PART = 0` ✅
- **Firebase introduced:** `No (0)` ✅
- **Offline-first preserved:** `Yes` ✅
- **Hafs original audio tracking engine modified:** `No` ✅
- **Source code files modified in Task 25:** **0 files** (no reproducible defects existed in Sections 1 or 2; no speculative edits made).

---

## Section D — Qaloon Delivery Package Technical & Legal Evaluation

**Inspected Paths (Read-Only):**
- `E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery\`
- `E:\مصاحف القراءات الصغرى والكبرى\1.مصحف قالون من الشاطبية والطيبة.pdf`

### D.1 Package Structure & Integrity Audit

| Artifact | Size / Count | Verification Result |
|---|---|---|
| `data/quran_qaloon.json` | 2,159,146 bytes | Valid UTF-8 JSON; **114 surahs**, **6,214 ayahs**, **0 empty ayahs** |
| `data/quran_qaloon.min.json` | 1,834,670 bytes | Deep-equal (`==`) to `quran_qaloon.json` ✅ |
| `data/quran_qaloon_text_only.json` | 1,707,645 bytes | Valid JSON; **114 surahs**, **6,214 ayahs** |
| `fonts/qaloon.ttf` | 260,592 bytes | Valid TrueType header (`00010000`) ✅ |
| `fonts/qaloon.woff2` | 91,112 bytes | Valid WOFF2 header (`774F4632`) ✅ |
| `review/index.html` | 15,664 bytes | Standalone RTL reviewer UI with `localStorage`, JSON export/import |
| `review/review_data.js` | 1,604,899 bytes | Contains **359** unverified items (`probable` + `needs_review` + `general`) |
| `review/pages/` | **242** JPG files | Page renders mapped by `pdf_page` (`0004.jpg`, etc.) |
| `review/fonts/` | Present (`True`) | Local font copy matches `@font-face` path in `review/index.html` ✅ |
| `tools/` | `build_final.py`, `build_text_json.py`, `quran_pdf_extract.py`, `ref/QaloonData_v10.json`, `work/m1_extracted.json` | Deterministic rebuild pipeline verified |

### D.2 Notes Breakdown & Quality Defects Found

Total extracted notes: **1,555** (`1,383` attached to ayahs + `172` in `notes_needing_placement`):
- `verified` (automated match only): **1,196** (76.9%)
- `probable` (approximate match, attached to ayah): **187** (12.0%)
- `needs_review` (unmatched, in `notes_needing_placement`): **58** (3.7%)
- `general` (general note without specific word, in `notes_needing_placement`): **114** (7.3%)
- `reviewed` (human-verified): **0 (0.0%)**

**Concrete Technical Flaws Identified in `Qaloon_Delivery` & `tools/build_final.py`:**
1. **Zero Human Review (`0 / 1,555`):** No note has been reviewed by a qualified Qira'at specialist.
2. **Misleading `verified` Label & Blind Spot in `review/index.html`:**
   - `build_final.py` (lines 152–156) assigns `status: "verified"` not only to exact matches, but also to **fuzzy matches** (`sc >= 0.85` with `match: "letters+ayah_number"`), contradicting `note_status_legend` (`"مطابق حرفياً للنص الرسمي"`).
   - `build_final.py` (line 168) **excludes all `verified` items** from `review_data.js`, so human reviewers using `review/index.html` cannot audit or catch false positives among the 1,196 auto-matched notes.
3. **Aggressive `'ه'` Stripping Risk:** `build_final.py` (`key()`, lines 40–45) drops the Arabic letter `ه` by default because shadda in PDF text extracts as `ه`. This can produce false-positive collisions on short words differing only by `ه` (e.g., `لهم` vs `لم`).
4. **Duplicate Notes:** **9 duplicate notes** were detected in `quran_qaloon.json` across the 193 multi-note ayahs.
5. **Missing Inline Color-Span Metadata:** Page 2 of `1.مصحف قالون من الشاطبية والطيبة.pdf` documents an explicit color-coding system (e.g., green for `مد التعظيم من الطيبة`, `الإدغام الناقص من الطيبة في اللام والراء`, `ميم الجمع`, red/purple for `الحرف المختلف`). While `quran_qaloon.json` preserves a `tayyiba` text field on notes, it does **not** carry per-word inline color-span coordinates or rule tags to reproduce the Mushaf's color coding on the Quranic text itself.
6. **Reproducibility Strength:** `build_final.py` cleanly preserves `work/m1_extracted.json` and `ref/QaloonData_v10.json` and reapplies exported `review_decisions.json` deterministically without mutating raw extraction outputs.

### D.3 Legal & Licensing Assessment — `BLOCKED_BY_LICENSE`

Inspection of `1.مصحف قالون من الشاطبية والطيبة.pdf` (605 pages, PDF metadata author: `علي صالح`, created with Microsoft Word 2013):
- **Page 1 explicit copyright restriction:**
  > **«لا يسمح بطبعه إلا بإذن خطي من معده»**
- **Legal Verdict:** **`BLOCKED_BY_LICENSE`**
  - Providing the PDF file or an extracted JSON derivative does **not** grant legal permission to extract marginalia, digitize, redistribute, or bundle the author's scholarly notes inside Zad Al-Dhaker.
  - **Base Quranic text & font (`QaloonData_v10.json`, `qaloon.ttf`):** Originate from KFGQPC (King Fahd Glorious Quran Printing Complex) and are usable subject to KFGQPC attribution and strict non-alteration of the Quranic text.
  - **Marginal notes (1,555 Shatibiyyah/Tayyibah notes):** Cannot be integrated into the app until **explicit written permission** is obtained from the author/rights-holder (or an independently licensed open scholarly dataset is used instead).

---

## Section E — Section 3 Architectural Blueprint (Ali Al-Nahhas / Shatibiyyah & Tayyibah Layer)

> **Design Only — Not Implemented.** To be executed only after legal clearance and human review gate are satisfied.

1. **Architecture Principle (Overlay, Not Fork):** Never alter or fork the Hafs Mushaf or the 7 existing Quranpedia Riwayat viewers. Model Shatibiyyah/Tayyibah marginalia as an **optional, downloadable scholarly overlay pack** layered on top of canonical KFGQPC Riwayah text (matching the `Qaloon_Delivery` hybrid approach).
2. **Core Data Model (`lib/quran/models/quran_scholarly_margin_models.dart`):**
   - `ScholarlyMarginPackManifest`: `packId`, `riwayahId`, `title`, `author`, `licenseApprovalRef`, `schemaVersion`, `ayahCount`, `noteCount`, `reviewedCount`.
   - `ScholarlyMarginNote`: `id`, `surah`, `ayah` (in target Riwayah verse count), `ayahKufiRef`, `wordText`, `wordIndex`, `page`, `shatibiyyahNote`, `tayyibaAddition`, `prefix`, `reviewStatus` (`reviewed` | `verified_exact` | `probable` | `needs_review` | `general`), `colorCategory` (optional).
3. **Strict Confidence & Visibility Gating:**
   - **Production UI default:** Render **only** `reviewed` (and optionally `verified_exact` if explicitly approved by the scholarly reviewer).
   - **Never render** `probable` or `needs_review` notes in production user-facing UI.
   - Display `general` page-level notes only in a dedicated "ملاحظات الصفحة" footer section, never falsely attached to a specific word.
4. **Human-Review Pipeline Hardening (Pre-Integration):**
   - Patch `build_final.py` (in the external prep pipeline) to: (a) separate `verified_exact` from `verified_fuzzy`, (b) include fuzzy matches and random spot-check samples in `review_data.js`, (c) deduplicate the 9 duplicate notes, and (d) require a signed `review_decisions.json` before packaging.
5. **Offline-First Storage & On-Demand Download:**
   - Store each Riwayah's marginalia pack as a versioned compressed JSON file (`<appDocs>/quran_margin_packs/<packId>.json.gz`) managed by a dedicated `QuranMarginPackStore` (under 500 lines, zero Firebase).
6. **Non-Intrusive UI Integration:**
   - Inside the existing Riwayah reader (`MushafRiwayahReaderCanvas`), add an optional toggle chip: **"هوامش الشاطبية والطيبة"** (off by default unless pack is installed).
   - Tapping a noted word opens a compact bottom card showing: **الشاطبية** (base note) and **زيادة الطيبة** (visually badged in green when `tayyiba != null`), plus source attribution.
7. **Shatibiyyah vs. Tayyibah Visual Separation:**
   - Keep Shatibiyyah (base) and Tayyibah (additions) visually distinct via badge + color accent (mirroring Page 2 of the source Mushaf) without altering Uthmani glyphs or diacritics.
8. **Multi-Riwayah Scaling Strategy:**
   - Reuse the exact same schema and store for future cleared Mushafs (Warsh, Shubah, Douri, Sousi, Bazzi, Qunbul, etc.), keyed by `riwayahId` and verified KFGQPC verse count.
9. **Legal & Provenance Gate (Mandatory Pre-Flight):**
   - Every pack manifest must reference a recorded license/written-permission entry in `docs/qiraat_final_completion/LICENSES.md` before any asset or download URL is added to the catalog.
10. **Automated Verification Gate:**
    - Schema integrity test verifying: 114 surahs, exact Riwayah ayah count, 0 duplicate note IDs, 0 `probable`/`needs_review` leaks into production queries, offline reload persistence, and `OVER_500 = 0`.

---

## Section F — Explicit Answers to the 5 Final Decision Questions

1. **Are Sections 1 and 2 genuinely stable and ready to be frozen?**  
   **Yes.** Both Sections 1 and 2 are **`STABLE_WITH_DOCUMENTED_LIMITATIONS`**. All 49 core Qira'at/Riwayat/Review/Audio tests pass, `lib/quran/` has 0 analyzer issues, `OVER_500 = 0`, `PART = 0`, and live Galaxy S24 Ultra screenshots confirm clean RTL rendering and zero overflow.

2. **Are there any remaining defects in Sections 1 or 2?**  
   **No reproducible code defects were found in Sections 1 or 2.** The only documented limitations are external/non-code items:
   - Al-Bazzi Surah 64 Ayah 1 (`files.quranpedia.net/recitations/268/064001.mp3`) returns `HTTP 404` on the remote server.
   - 12 Rawis remain `MISSING_TEXT` due to lack of verified complete digital text dumps.
   - Live human microphone recitation across the 7 non-Hafs Riwayat still requires a qualified human reciter.
   - (Outside Sections 1 & 2, 4 pre-existing unrelated tests fail in Prayer/Ramadan/Home/Phase-3-Tafsir modules.)

3. **Is the `Qaloon_Delivery` package technically ready for direct app integration?**  
   **No.** While the architectural approach (KFGQPC base text + JSON marginalia + HTML review tool) is sound and the Quranic text/font are intact, the dataset is **not** ready for direct production integration because: `0 / 1,555` notes are human-reviewed, `172` notes are unplaced (`58 needs_review` + `114 general`), `187` are only `probable`, `9` duplicate notes exist, fuzzy matches are bundled under `verified` and hidden from the review UI, and inline word-color metadata is absent.

4. **Is the `Qaloon_Delivery` package legally cleared for app integration?**  
   **No — `BLOCKED_BY_LICENSE`.** Page 1 of `1.مصحف قالون من الشاطبية والطيبة.pdf` explicitly states **«لا يسمح بطبعه إلا بإذن خطي من معده»**. Written permission from the author/rights-holder is mandatory before integrating or redistributing the extracted marginal notes.

5. **What exact prerequisites must be satisfied before starting Section 3 implementation?**
   1. **Legal Clearance:** Obtain and archive explicit written permission from the author/rights-holder of `1.مصحف قالون من الشاطبية والطيبة.pdf` (or substitute an openly licensed scholarly source).
   2. **Human Scholarly Review:** Complete review of the `359` unverified notes (`187 probable` + `58 needs_review` + `114 general`) and spot-check the fuzzy `verified` matches using `review/index.html`, exporting `review_decisions.json`.
   3. **Data Cleanup Rebuild:** Fix duplicate notes (`9`), separate `verified_exact` from fuzzy matches, and rebuild `quran_qaloon.min.json` cleanly via `build_final.py --decisions review_decisions.json`.
   4. **Explicit Approval to Begin Section 3:** Formal sign-off to implement the overlay architecture defined in Section E on top of frozen Sections 1 & 2.
