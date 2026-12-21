# Phase 3 — Reverse Engineering & Requirements Research Package

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)  
**Phase:** Phase 3 — Quranic I'rab, Arabic Morphology, Unified Word Card, Tafsir Manager & Quranic Notes  
**Status:** Research & Architecture Specification Only (**Zero source code modified; no APK built; awaiting explicit approval before implementation.**)

---

## Package Index (All 17 Deliverables)

| Document | Deliverables Covered |
|---|---|
| [01_existing_app_reverse_engineering.md](file:///e:/zad_aldhaker/docs/phase3_research/01_existing_app_reverse_engineering.md) | **#1** Existing Application Reverse Engineering Report, **#2** Existing Feature Inventory, Existing User Workflows |
| [02_external_research_and_catalogs.md](file:///e:/zad_aldhaker/docs/phase3_research/02_external_research_and_catalogs.md) | **#3** External Requirements Research Report, **#4** Authoritative Data Sources Catalog, **#5** GitHub Repositories Catalog, **#6** Academic References Catalog, **#7** Comparable Applications Analysis |
| [03_requirements_and_traceability.md](file:///e:/zad_aldhaker/docs/phase3_research/03_requirements_and_traceability.md) | **#8** Functional Requirements (`IR`, `MR`, `WC`, `TM`, `QN`), **#9** Non-Functional Requirements (`NFR-001..012`), **#10** Requirements Traceability Matrix |
| [04_data_architecture_and_ux.md](file:///e:/zad_aldhaker/docs/phase3_research/04_data_architecture_and_ux.md) | **#11** Proposed Data Architecture, **#12** Database Schema Proposal (`RamadanDatabase` v4 + read-only `quran_linguistic.db`), **#13** UI/UX Workflows & Wireframes |
| [05_licensing_risks_roadmap_and_acceptance.md](file:///e:/zad_aldhaker/docs/phase3_research/05_licensing_risks_roadmap_and_acceptance.md) | **#14** Security, Licensing & Attribution Assessment, **#15** Technical Risks & Unresolved Questions, **#16** Prioritized Implementation Roadmap, **#17** Test & Acceptance Criteria |

---

## Executive Highlights & Decisions Needed Before Implementation

1. **Zero Existing Code Broken:** All 65 files in `lib/quran/` are `< 500` lines with zero `part`/`part of`. Phase 3 will add new modular services/sheets without touching the recitation tracking engine or starting RC-3.
2. **Recommended Build Order:** `Stage 3.1 (Quranic Notes)` → `Stage 3.2 (Tafsir Manager)` → `Stage 3.3 (Morphology & I'rab Data Layer)` → `Stage 3.4 (Unified Word Card)`.
3. **Critical Licensing Gate:** **Quranic Arabic Corpus (QAC)** is **GNU GPL** (copyleft). Before implementing Stage 3.3, confirm whether to use **MASAQ** (after verifying its Mendeley CC license) or adopt GPL-compatible handling for QAC.
4. **4 Open Decisions (`[OPEN]` in `05_licensing_risks_roadmap_and_acceptance.md`):**
   - **Q1:** Bundle the `~3 MB` compressed linguistic SQLite pack inside the APK or download on first use?
   - **Q2:** In QCF Mushaf mode, open `UnifiedWordCardSheet` via a button in `AyahContextMenu` *(recommended)* or directly on word tap?
   - **Q3:** Confirm Tafsir pack sources (`QuranEnc` official API + verified classical packs).
   - **Q4:** Confirm Morphology/I'rab dataset license choice (MASAQ vs QAC).
