# Phase 3 — Parts 6 & 7: Proposed Data Architecture, SQLite Schema & UI/UX Workflows

**Project:** Zad Al-Dhaker (`E:\zad_aldhaker`)  
**Database Baseline:** `RamadanDatabase` (`ramadan_local.db`, currently **version 3**, exposing `rawDatabase` for modular stores).

---

## 1. Proposed Data Architecture (Deliverable 11)

### 1.1 Architectural Principles
1. **Zero Quran Text Duplication:** Never duplicate the 6,236 Quranic verses across new tables. Every new entity anchors strictly to canonical Quran coordinates: `(surah: 1..114, ayah: 1..286, word_index: 0..N)` where `word_index` is 0-based Uthmani word index (aligned via `QuranWordTokenHelper`).
2. **Offline-First Modular Storage:**
   - **Personal User Data (`quran_notes`):** Lives directly inside `RamadanDatabase` (`ramadan_local.db`, bumped to **version 4**) via a dedicated modular store `QuranNotesStore` (mirroring `QuranHifzAnalyticsStore` pattern — zero bloat in `RamadanDatabase`). Automatically travels with JSON backup/restore.
   - **Tafsir Catalog & Downloaded Packs (`quran_tafsir_packs` + per-pack compressed JSON or SQLite table):**
     - Bundled assets (`tafsir_saadi.json.gz`, `quran_with_tafsir` Al-Muyassar) remain **built-in** (zero migration disruption, instant offline load).
     - Downloaded classical Tafsirs (Ibn Kathir, Tabari, Qurtubi, etc.) are stored in app documents directory (`<appDocs>/quran_packs/tafsir_<pack_id>.json.gz` or dedicated per-pack SQLite file) and indexed in `quran_tafsir_packs` metadata table in `ramadan_local.db` — keeping `ramadan_local.db` fast and allowing clean single-file deletion (`rm`) when a user uninstalls a Tafsir!
   - **Morphology & I'rab Linguistic Pack (`quran_linguistic.db` — read-only prebuilt SQLite or compressed pack):**
     - ~77,430 words of morphology + I'rab is best stored in a **separate read-only SQLite database** (`quran_linguistic.db`, ~6–10 MB uncompressed / ~2.5–3.5 MB `.gz` bundled or on-demand downloaded) opened via `sqflite` in read-only mode, rather than inserting 77,430 static rows into the user's mutable `ramadan_local.db`!
     - **Benefits:** Instant `< 5 ms` indexed lookup by `(surah, ayah, word_index)` and by `root`; zero impact on `ramadan_local.db` backup size; independent dataset versioning & updates!

### 1.2 Word Index Alignment Strategy
- Existing `QuranWordTokenHelper` (`lib/quran/services/quran_audio_helpers.dart`) already resolves QCF glyph tokens vs Uthmani tokens (including `۞` Hizb rub verses).
- External linguistic corpora (MASAQ / QAC) use **1-based** word positions (`1..M`).
- `QuranLinguisticStore` maps `uthmaniWordIndex0 + 1` → dataset `word_pos`, with a lightweight normalization fallback (comparing stripped Uthmani token text within `±1` offset) to guarantee 100% alignment even on edge-case Rasm Uthmani splits (e.g., `يَـٰٓأَيُّهَا`, `هَـٰٓؤُلَآءِ`).

---

## 2. Database Schema Proposal (Deliverable 12)

### 2.1 User Database (`RamadanDatabase` v3 → v4 Migration)
Add 2 lightweight, indexed tables via `_createQuranPhase3TablesV4(DatabaseExecutor db)` (using `CREATE TABLE IF NOT EXISTS`, preserving all v1–v3 tables):

```sql
-- 1. Personal Quranic Notes (Ayah-level when word_index IS NULL, Word-level when >= 0)
CREATE TABLE IF NOT EXISTS quran_notes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  surah INTEGER NOT NULL,
  ayah INTEGER NOT NULL,
  word_index INTEGER,                 -- NULL = ayah note; 0-based = word note
  page_number INTEGER NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  body TEXT NOT NULL,
  tags_csv TEXT NOT NULL DEFAULT '',  -- e.g. 'تدبر,حفظ'
  color_hex TEXT,                     -- optional subtle accent tag
  is_pinned INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,           -- ISO-8601 UTC
  updated_at TEXT NOT NULL            -- ISO-8601 UTC
);

CREATE INDEX IF NOT EXISTS idx_quran_notes_location
  ON quran_notes (surah, ayah, word_index);
CREATE INDEX IF NOT EXISTS idx_quran_notes_updated
  ON quran_notes (is_pinned DESC, updated_at DESC);

-- 2. Tafsir Manager Pack Registry (tracks bundled + downloaded offline packs)
CREATE TABLE IF NOT EXISTS quran_tafsir_packs (
  pack_id TEXT PRIMARY KEY,           -- e.g. 'saadi', 'muyassar', 'ibn_kathir', 'tabari'
  name_ar TEXT NOT NULL,
  author_ar TEXT NOT NULL,
  language TEXT NOT NULL DEFAULT 'ar',
  is_bundled INTEGER NOT NULL DEFAULT 0,
  is_installed INTEGER NOT NULL DEFAULT 0,
  is_enabled INTEGER NOT NULL DEFAULT 1,
  sort_order INTEGER NOT NULL DEFAULT 0,
  file_path TEXT,                     -- local path for downloaded packs
  size_bytes INTEGER NOT NULL DEFAULT 0,
  version TEXT NOT NULL DEFAULT '1.0',
  source_name TEXT NOT NULL,          -- e.g. 'QuranEnc', 'KFGQPC'
  source_url TEXT NOT NULL DEFAULT '',
  license_id TEXT NOT NULL DEFAULT '',
  downloaded_at TEXT
);
```

### 2.2 Dedicated Read-Only Linguistic SQLite Schema (`quran_linguistic.db`)
*(Kept separate from `ramadan_local.db` so user backups stay tiny and linguistic updates are atomic)*:

```sql
CREATE TABLE linguistic_metadata (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL                 -- version, source_name, license_id, build_date
);

CREATE TABLE quran_word_morphology (
  surah INTEGER NOT NULL,
  ayah INTEGER NOT NULL,
  word_pos INTEGER NOT NULL,          -- 1-based canonical Uthmani word index
  word_uthmani TEXT NOT NULL,
  root TEXT,                          -- Arabic consonantal root e.g. 'رحم'
  lemma TEXT,                         -- Canonical lemma e.g. 'رَحِيم'
  pattern TEXT,                       -- Morphological wazn e.g. 'فَعِيل'
  pos_ar TEXT NOT NULL,               -- e.g. 'اسم', 'فعل ماضٍ', 'حرف جر'
  segments_json TEXT,                 -- [{"type":"prefix","text":"بِ","tag":"حرف جر"}, ...]
  features_json TEXT,                 -- {"gender":"M","number":"S","case":"GEN",...}
  gloss_ar TEXT,                      -- concise Arabic lexical meaning (Gharib)
  PRIMARY KEY (surah, ayah, word_pos)
);

CREATE INDEX idx_morph_root ON quran_word_morphology (root);
CREATE INDEX idx_morph_lemma ON quran_word_morphology (lemma);

CREATE TABLE quran_word_irab (
  surah INTEGER NOT NULL,
  ayah INTEGER NOT NULL,
  word_pos INTEGER NOT NULL,          -- 1-based word index (0 = ayah-level summary)
  role_ar TEXT,                       -- الموقع الإعرابي e.g. 'مضاف إليه'
  case_ar TEXT,                       -- الحالة الإعرابية e.g. 'مجرور'
  case_sign_ar TEXT,                  -- علامة الإعراب e.g. 'الكسرة الظاهرة'
  governor_word_pos INTEGER,          -- العامل (head word_pos if structured)
  relation_ar TEXT,                   -- العلاقة النحوية
  irab_detail_ar TEXT NOT NULL,       -- الإعراب التفصيلي الواضح
  PRIMARY KEY (surah, ayah, word_pos)
);
```

---

## 3. UI/UX Workflows & Wireframe Descriptions (Deliverable 13)

### Core UX Guardrails
- **Mushaf canvas stays 100% calm:** zero new persistent buttons on top/bottom bars.
- **Contextual sheets over full-screen pushes:** Word Card, Note Editor, and Tafsir Manager open as clean RTL bottom sheets (`showModalBottomSheet` / `DraggableScrollableSheet`).
- **Existing 4-button bottom dock (`التلاوة | المراجعة | الفهرس | الأدوات`) and right-side `MushafToolsSidebar` remain intact.**

### Workflow 1 & 2: Selecting a Word → Opening the Unified Word Card
- **Trigger:**
  - In Tajweed mode: tapping a word opens `UnifiedWordCardSheet` (preserving current behavior).
  - In QCF mode: tapping a word selects the ayah & shows `AyahContextMenu` with a prominent pill **`بطاقة الكلمة`** (plus word preview) — OR optional user toggle in Settings for direct word-card tap. (Never interrupts Review Mode!)
- **Wireframe (`UnifiedWordCardSheet` — RTL, `maxHeight: 0.80`):**
```text
+-----------------------------------------------------+
|                  ━━━━ (drag handle)                 |
|  ٱلرَّحِيمِ                      [🔊 نطق]  [📝 ملاحظة] |
|  سورة الفاتحة • الآية ١                             |
+-----------------------------------------------------+
|  [ المعنى والتجويد ]  [ الصرف ]  [ الإعراب ]        |  <-- 3 clean segmented pills
+-----------------------------------------------------+
|  (Tab 1: المعنى والتجويد)                           |
|  • المعنى: ذو الرحمة الواسعة ...                    |
|  • أحكام التجويد: لام شمسية • مد عارض للسكون        |
|                                                     |
|  (Tab 2: الصرف)                                     |
|  الجذر: [ ر ح م ]   المدخل: رَحِيم   الوزن: فَعِيل   |
|  النوع: اسم (صفة مشبهة)   التحليل: ٱل + رَحِيمِ     |
|  [ 🔍 آيات بنفس الجذر (١١٥ موضع) > ]                |
|                                                     |
|  (Tab 3: الإعراب)                                   |
|  الموقع: نعت ثانٍ  |  الحالة: مجرور  |  العلامة: الكسرة |
|  الإعراب: نعت مجرور وعلامة جره الكسرة الظاهرة...    |
+-----------------------------------------------------+
|  [ 📖 فتح التفسير الكامل للآية ]                    |
+-----------------------------------------------------+
```

### Workflow 3 & 4: Viewing I'rab & Morphology
- Inside `UnifiedWordCardSheet`, switching between `المعنى والتجويد` / `الصرف` / `الإعراب` is instant (0 network calls, `< 50 ms` local lookup).
- Tapping `[ 🔍 آيات بنفس الجذر ]` opens a compact list sheet showing all verses sharing that root (`surah`, `ayah`, highlighted word) with one-tap jump to the Mushaf page.
- Full-ayah I'rab summary is also accessible from a compact chip inside `AyahDetailsSheet`.

### Workflow 5: Switching & Managing Tafsirs (`Tafsir Manager`)
- **Inside `AyahDetailsSheet` (Tab 0: `التفسير`):**
  - Top horizontal scrollable chips of **enabled Tafsirs** (e.g., `[ السعدي ] [ الميسر ] [ ابن كثير ] [ ⚙ إدارة ]`).
  - Tapping a chip switches the displayed Tafsir immediately; tapping `⚙ إدارة` (or `مدير التفاسير` in `MushafToolsSidebar`) opens `MushafTafsirManagerSheet`.
- **Inside `MushafTafsirManagerSheet`:**
  - Shows **التفاسير المثبتة (Installed)** with drag/up-down reorder, enable/disable toggle, version + source attribution, and delete button (non-bundled packs).
  - Shows **تفاسير متاحة للتحميل (Available Offline Packs)** with author, size (MB), source/license badge, and download progress button.

### Workflow 6: Creating & Managing Quranic Notes
- **Entry Points (no new top/bottom bar clutter):**
  1. `UnifiedWordCardSheet` header (`📝 ملاحظة` — creates a **word-level** note anchored to `(surah, ayah, wordIndex)`).
  2. `AyahContextMenu` (`ملاحظة` action / badge count — creates or opens **ayah-level** notes for `(surah, ayah)`).
  3. `MushafToolsSidebar` & `QuranHubPersonalTabs` (`ملاحظاتي` — browse/search all notes by text, tag, or surah, and tap any note to jump directly to its ayah/word).
- **Note Editor (`MushafNoteEditorSheet`):** Compact RTL sheet with anchored ayah/word preview, optional title, multi-line body, quick tag chips (`تدبر`, `حفظ`, `فائدة`, `تجويد`, `سؤال`), pin toggle, and Save/Delete actions.
