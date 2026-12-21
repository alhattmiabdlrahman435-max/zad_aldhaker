# Phase 3 — Known Limitations & Honest Gaps

1. **Rasm Uthmani Token Split Isolation (`1.17%` of words = `907 / 77,631`):**
   - On 204 of 6,236 ayahs, `qcf_quran_lite` Uthmani tokenization differs from QAC/mustafa0x on compound particles (e.g., `يَـٰٓأَيُّهَا`, `هَـٰٓؤُلَآءِ`, `۞`). Per Section 4 rules, ambiguous/unverified words are **isolated (`null`)** rather than guessed with silent `±1`.
2. **Syntactic Dependency Tree Diagrams (Visual Graph):**
   - `quran-morphology.txt` provides morphological tags, case/mood, and attached governors (*حروف الجر/النصب*), not full inter-word dependency arc edges (`head_word_pos` across distant words in an ayah). Therefore, `WordIrabSection` displays verified source tags + a derived Arabic summary, and does **not** render a dependency tree diagram or invent distant governors.
3. **GPL Licensing Consideration for `quran_morphology.tsv.gz`:**
   - Upstream QAC v0.4 is **GNU GPL**. Before commercial/closed-source Play Store release, either comply with GPL distribution terms or swap `quran_morphology.tsv.gz` for a verified CC-BY dataset (e.g., MASAQ).
4. **Live Download of Optional Tafsir Packs:**
   - Optional packs (`QuranEnc` / `spa5k/tafsir_api`) require internet connectivity once to download; offline storage, integrity checking, and search were verified via simulated local gzipped pack tests.
