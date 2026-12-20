"""Deep read-only audit of Qaloon_Delivery package for Task 26."""
import json
from collections import Counter, defaultdict
from pathlib import Path

SRC = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery")
OUT = Path(r"E:\zad_aldhaker\tools\ali_alnahhas_pilot\audit_summary.json")

q_full = json.loads((SRC / "data/quran_qaloon.json").read_text(encoding="utf-8"))
q_min = json.loads((SRC / "data/quran_qaloon.min.json").read_text(encoding="utf-8"))
q_text = json.loads((SRC / "data/quran_qaloon_text_only.json").read_text(encoding="utf-8"))
m1 = json.loads((SRC / "tools/work/m1_extracted.json").read_text(encoding="utf-8"))
ref = json.loads((SRC / "tools/ref/QaloonData_v10.json").read_text(encoding="utf-8"))
rev_raw = (SRC / "review/review_data.js").read_text(encoding="utf-8")
rev = json.loads(rev_raw.removeprefix("window.REVIEW=").rstrip(";"))

# 1. Cross-file consistency
surah_count = len(q_full["surahs"])
ayah_count = sum(len(s["ayahs"]) for s in q_full["surahs"])
text_ayah_count = sum(len(s["ayahs"]) for s in q_text["surahs"])
ref_ayah_count = len(ref)

# Compare text_only vs full vs ref
text_mismatches = 0
empty_ayahs = 0
for s_full, s_txt in zip(q_full["surahs"], q_text["surahs"]):
    for a_full, a_txt in zip(s_full["ayahs"], s_txt["ayahs"]):
        if not a_full["text"].strip():
            empty_ayahs += 1
        if a_full["text"] != a_txt["text"]:
            text_mismatches += 1

# 2. Notes audit
attached_notes = []
status_counter = Counter()
match_counter = Counter()
seen_keys = defaultdict(list)
multi_note_ayahs = 0
with_tayyiba = 0
with_word = 0
without_word = 0
id_counter = Counter()

for s in q_full["surahs"]:
    for a in s["ayahs"]:
        ns = a.get("notes", [])
        if len(ns) > 1:
            multi_note_ayahs += 1
        for n in ns:
            attached_notes.append((s["number"], a["number"], n))
            status_counter[n["status"]] += 1
            match_counter[n.get("match", "none")] += 1
            id_counter[n["id"]] += 1
            if n.get("tayyiba"):
                with_tayyiba += 1
            if n.get("word"):
                with_word += 1
            else:
                without_word += 1
            k = (s["number"], a["number"], n.get("word", ""), n.get("note", ""))
            seen_keys[k].append(n["id"])

unplaced = q_full.get("notes_needing_placement", [])
for n in unplaced:
    status_counter[n["status"]] += 1
    id_counter[n["id"]] += 1
    if n.get("tayyiba"):
        with_tayyiba += 1

duplicates = [
    {"surah": k[0], "ayah": k[1], "word": k[2], "note": k[3][:80], "ids": v}
    for k, v in seen_keys.items()
    if len(v) > 1
]
duplicate_ids = [i for i, c in id_counter.items() if c > 1]

# 3. m1_extracted.json deep audit (colors, highlights, coordinates, warnings)
m1_pages = m1["pages"]
m1_note_colors = Counter()
m1_note_sources = Counter()
m1_hl_categories = Counter()
m1_hl_colors = Counter()
m1_hl_with_bbox = 0
m1_hl_without_bbox = 0
m1_markers_total = 0
m1_markers_with_bbox = 0
m1_warnings_total = 0
m1_notes_total = 0
m1_footnotes_total = 0
m1_notes_with_y = 0
m1_page_sizes = Counter()

for p in m1_pages:
    m1_page_sizes[tuple(round(v, 1) for v in p["size"])] += 1
    m1_warnings_total += len(p.get("warnings", []))
    for m in p.get("ayah_markers", []):
        m1_markers_total += 1
        if m.get("bbox"):
            m1_markers_with_bbox += 1
    for h in p.get("highlights", []):
        m1_hl_categories[h["category"]] += 1
        m1_hl_colors[h["color"]] += 1
        if h.get("bbox"):
            m1_hl_with_bbox += 1
        else:
            m1_hl_without_bbox += 1
    for n in p.get("notes", []):
        m1_notes_total += 1
        m1_note_sources[n.get("source", "unknown")] += 1
        if n.get("y") is not None:
            m1_notes_with_y += 1
        for c in n.get("colors", []):
            m1_note_colors[c] += 1
    for fn in p.get("footnotes", []):
        m1_footnotes_total += 1
        m1_note_sources[fn.get("source", "unknown")] += 1
        if fn.get("y") is not None:
            m1_notes_with_y += 1
        for c in fn.get("colors", []):
            m1_note_colors[c] += 1

# 4. review_data.js audit
rev_status = Counter(it["status"] for it in rev["items"])
rev_pages = {it["pdf_page"] for it in rev["items"]}
actual_jpgs = {int(p.stem) for p in (SRC / "review/pages").glob("*.jpg")}
missing_review_jpgs = sorted(rev_pages - actual_jpgs)

summary = {
    "cross_file": {
        "full_equals_min": q_full == q_min,
        "surahs": surah_count,
        "ayahs_full": ayah_count,
        "ayahs_text_only": text_ayah_count,
        "ayahs_ref_v10": ref_ayah_count,
        "text_mismatches_full_vs_text_only": text_mismatches,
        "empty_ayahs": empty_ayahs,
    },
    "notes": {
        "declared_stats": q_full["stats"],
        "actual_attached": len(attached_notes),
        "actual_unplaced": len(unplaced),
        "actual_total": len(attached_notes) + len(unplaced),
        "status_breakdown": dict(status_counter),
        "verified_match_type_breakdown": dict(match_counter),
        "multi_note_ayahs": multi_note_ayahs,
        "with_tayyiba": with_tayyiba,
        "attached_with_word": with_word,
        "attached_without_word": without_word,
        "duplicate_ids": duplicate_ids,
        "exact_duplicate_groups_count": len(duplicates),
        "exact_duplicate_groups": duplicates,
    },
    "m1_extracted": {
        "total_pages": len(m1_pages),
        "page_sizes": {str(k): v for k, v in m1_page_sizes.items()},
        "notes_count": m1_notes_total,
        "footnotes_count": m1_footnotes_total,
        "notes_with_y": m1_notes_with_y,
        "note_sources": dict(m1_note_sources),
        "note_colors": dict(m1_note_colors),
        "highlights_total": m1_hl_with_bbox + m1_hl_without_bbox,
        "highlights_with_bbox": m1_hl_with_bbox,
        "highlights_without_bbox": m1_hl_without_bbox,
        "highlight_categories": dict(m1_hl_categories),
        "highlight_colors": dict(m1_hl_colors),
        "ayah_markers_total": m1_markers_total,
        "ayah_markers_with_bbox": m1_markers_with_bbox,
        "warnings_total": m1_warnings_total,
    },
    "review_tool": {
        "review_items_total": len(rev["items"]),
        "review_status_breakdown": dict(rev_status),
        "unique_review_pages": len(rev_pages),
        "actual_jpg_files": len(actual_jpgs),
        "missing_review_jpgs": missing_review_jpgs,
    },
}

OUT.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
print(json.dumps(summary, ensure_ascii=False, indent=2))
