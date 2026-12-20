"""Isolated Qaloon conversion pilot for Task 26.

Reads read-only from E:\\مصاحف القراءات الصغرى والكبرى\\Qaloon_Delivery\\Qaloon_Delivery\\
and generates:
  1. output/qaloon_full_structured.json  (114 surahs, 6,214 ayahs, 1,555 notes)
  2. output/qaloon_pilot_sample.json     (diverse pilot sample covering all 7 required cases)
  3. review/review_data_pilot.js         (enhanced review tool dataset with colors, confidence, reasons)

Never modifies original source files. Never fabricates human verification.
"""
import argparse
import json
import re
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

SRC_ROOT = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery")
PILOT_ROOT = Path(r"E:\zad_aldhaker\tools\ali_alnahhas_pilot")

COLOR_MAP = {
    "#00b050": ("tayyiba", "مد التعظيم / زيادات الطيبة"),
    "#ff0000": ("different_letter", "الحرف المختلف / خلاف الشاطبية"),
    "#7030a0": ("meem_jam_silah", "صلة ميم الجمع"),
    "#e36c0a": ("ghunna_lam_ra_tayyiba", "الغنة في اللام والراء من الطيبة"),
    "#002060": ("secondary_accent", "لون فرعي في الهامش"),
    "#000000": ("standard_margin", "نص هامش اعتيادي"),
}

COLOR_PRIORITY = ["#00b050", "#ff0000", "#7030a0", "#e36c0a", "#002060", "#000000"]


def strip_ar(s: str) -> str:
    s = unicodedata.normalize("NFKC", s or "")
    s = "".join(c for c in s if not unicodedata.category(c).startswith("M"))
    s = re.sub(r"[\u0610-\u061a\u06d6-\u06ed\u0640\u08d3-\u08ff]", "", s)
    s = s.translate(str.maketrans("أإآٱىة", "اااايه"))
    return re.sub(r"[^ء-ي]", "", s)


def find_word_position(ayah_text: str, word_phrase: str | None):
    if not ayah_text or not word_phrase:
        return None
    words = ayah_text.split()
    phrase_words = word_phrase.split()
    n = len(phrase_words)
    if n == 0 or n > len(words):
        return None
    target = strip_ar(word_phrase)
    for i in range(len(words) - n + 1):
        cand = " ".join(words[i : i + n])
        if cand == word_phrase or strip_ar(cand) == target:
            return {"start_index": i, "end_index": i + n - 1, "mapping_reliable": True}
    return None


def build_m1_lookup(m1_doc: dict):
    """Map note id 'pXXXX-k' back to raw m1_extracted.json entry (colors, y, footnote, size)."""
    lookup = {}
    for p in m1_doc["pages"]:
        pdf_page = p["pdf_page"]
        printed_page = p.get("printed_page")
        w, h = p["size"]
        combined = p.get("notes", []) + p.get("footnotes", [])
        for k, raw in enumerate(combined):
            nid = f"p{pdf_page:04d}-{k}"
            lookup[nid] = {
                "pdf_page": pdf_page,
                "printed_page": printed_page,
                "page_width_pt": round(float(w), 1),
                "page_height_pt": round(float(h), 1),
                "y": raw.get("y"),
                "footnote": bool(raw.get("footnote", False)),
                "colors": raw.get("colors", ["#000000"]),
                "source": raw.get("source", "shatibiyya"),
                "word_raw": raw.get("word_raw", ""),
                "raw_text": raw.get("text", ""),
                "raw_tayyiba": raw.get("tayyiba_text", ""),
            }
    return lookup


def pick_semantic_color(colors: list[str], has_tayyiba: bool):
    normalized = [c.lower() for c in (colors or ["#000000"])]
    if has_tayyiba and "#00b050" not in normalized:
        normalized.append("#00b050")
    primary = "#000000"
    for c in COLOR_PRIORITY:
        if c in normalized:
            primary = c
            break
    cat, label = COLOR_MAP.get(primary, ("standard_margin", "نص هامش اعتيادي"))
    return {
        "primary_hex": primary,
        "category": cat,
        "label_ar": label,
        "all_extracted_hex": sorted(set(normalized)),
    }


def map_status_and_confidence(legacy_status: str, match_type: str | None):
    if legacy_status == "reviewed":
        return "HUMAN_VERIFIED", 1.0, "human_reviewed_decision"
    if legacy_status == "verified":
        if match_type == "exact":
            return "AUTO_MATCHED", 0.95, "exact_normalized_word_match_in_page_window"
        return "AUTO_MATCHED", 0.85, "fuzzy_letters_plus_kufi_ayah_proximity"
    if legacy_status == "probable":
        return "NEEDS_REVIEW", 0.65, "approximate_or_ambiguous_candidate_match"
    if legacy_status == "needs_review":
        return "NEEDS_REVIEW", 0.20, "unmatched_in_page_window"
    if legacy_status == "general":
        return "GENERAL_NOTE", 0.50, "general_note_without_specific_quran_word"
    return "EXTRACTED", 0.10, "raw_extracted_only"


def convert(decisions_path: Path | None = None):
    q_full = json.loads((SRC_ROOT / "data/quran_qaloon.json").read_text(encoding="utf-8"))
    m1_doc = json.loads((SRC_ROOT / "tools/work/m1_extracted.json").read_text(encoding="utf-8"))
    m1_lookup = build_m1_lookup(m1_doc)
    decisions = {}
    if decisions_path and decisions_path.exists():
        decisions = json.loads(decisions_path.read_text(encoding="utf-8"))

    # Separate clean Quranic text (no notes duplicated inside surahs)
    clean_surahs = []
    ayah_text_map = {}
    for s in q_full["surahs"]:
        ayahs = []
        for a in s["ayahs"]:
            ayahs.append({"number": a["number"], "text": a["text"]})
            ayah_text_map[(s["number"], a["number"])] = a["text"]
        clean_surahs.append(
            {
                "number": s["number"],
                "name": s["name"],
                "ayah_count": s["ayah_count"],
                "ayahs": ayahs,
            }
        )

    # Collect all notes (attached + unplaced)
    raw_entries = []
    for s in q_full["surahs"]:
        for a in s["ayahs"]:
            for n in a.get("notes", []):
                raw_entries.append((s["number"], a["number"], n))
    for n in q_full.get("notes_needing_placement", []):
        raw_entries.append((n.get("surah"), None, n))

    # Detect potential duplicates without deleting
    dup_groups = defaultdict(list)
    for surah, ayah, n in raw_entries:
        if surah is not None and ayah is not None:
            k = (surah, ayah, n.get("word") or "", n.get("note") or "")
            dup_groups[k].append(n["id"])

    notes = []
    status_counter = Counter()
    dup_count = 0

    for surah, ayah, n in raw_entries:
        nid = n["id"]
        meta = m1_lookup.get(nid, {})
        pdf_page = meta.get("pdf_page", n.get("page", 1))
        printed_page = meta.get("printed_page", n.get("page"))
        legacy_status = n["status"]
        v_status, confidence, reason = map_status_and_confidence(legacy_status, n.get("match"))

        word = n.get("word")
        ayah_txt = ayah_text_map.get((surah, ayah), "") if (surah and ayah) else ""
        word_pos = find_word_position(ayah_txt, word) if (ayah_txt and word) else None

        has_tayyiba = bool(n.get("tayyiba"))
        if meta.get("source") == "tayyiba":
            tariq_src = "tayyiba"
        elif has_tayyiba:
            tariq_src = "both"
        else:
            tariq_src = "shatibiyya"

        if legacy_status == "general":
            note_type = "general_page_note"
        elif meta.get("footnote"):
            note_type = "footnote"
        elif word:
            note_type = "word_margin"
        else:
            note_type = "ayah_margin"

        k = (surah, ayah, word or "", n.get("note") or "")
        group_ids = dup_groups.get(k, []) if (surah and ayah) else []
        is_dup = len(group_ids) > 1
        if is_dup:
            dup_count += 1

        record = {
            "id": nid,
            "surah": surah,
            "ayah": ayah,
            "ayah_kufi_in_pdf": n.get("ayah_kufi_in_pdf"),
            "word": word,
            "word_position": word_pos,
            "note_text": n.get("note", ""),
            "tayyiba_text": n.get("tayyiba"),
            "prefix": n.get("prefix"),
            "note_type": note_type,
            "tariq_source": tariq_src,
            "semantic_color": pick_semantic_color(meta.get("colors", ["#000000"]), has_tayyiba),
            "page": n.get("page", printed_page or pdf_page),
            "coordinates": {
                "pdf_page": pdf_page,
                "page_width_pt": meta.get("page_width_pt", 484.8),
                "page_height_pt": meta.get("page_height_pt", 700.2),
                "note_y_pt": meta.get("y"),
                "is_footnote": bool(meta.get("footnote", False)),
                "bbox_pt": None,
                "coordinates_reliable": meta.get("y") is not None,
            },
            "verification_status": v_status,
            "legacy_status": legacy_status,
            "confidence": confidence,
            "match_reason": reason,
            "possible_duplicate": is_dup,
            "duplicate_group_ids": group_ids if is_dup else [],
            "other_candidates": n.get("other_candidates", []),
            "data_source": "Qaloon_Delivery/data/quran_qaloon.json + tools/work/m1_extracted.json",
            "pdf_reference": {
                "file": "1.مصحف قالون من الشاطبية والطيبة.pdf",
                "pdf_page": pdf_page,
                "printed_page": printed_page,
            },
            "review_date": None,
            "reviewer_id": None,
            "reviewer_comment": None,
            "edit_history": [],
            "original_extracted": {
                "word_raw": meta.get("word_raw") or n.get("extracted_word") or "",
                "note_text": n.get("note", ""),
                "tayyiba_text": n.get("tayyiba"),
                "legacy_status": legacy_status,
                "surah": surah,
                "ayah": ayah,
                "word": word,
            },
        }

        # Apply human review decision if supplied (never fabricated)
        dec = decisions.get(nid)
        if dec:
            action = dec.get("decision")
            after = dec.get("after") or {}
            if action == "accept":
                record["verification_status"] = "HUMAN_VERIFIED"
                record["confidence"] = 1.0
            elif action == "edit":
                record["verification_status"] = "HUMAN_VERIFIED"
                record["surah"] = after.get("surah", record["surah"])
                record["ayah"] = after.get("ayah", record["ayah"])
                record["word"] = after.get("word", record["word"])
                new_txt = ayah_text_map.get((record["surah"], record["ayah"]), "")
                record["word_position"] = find_word_position(new_txt, record["word"])
                record["note_type"] = "word_margin" if record["word"] else "ayah_margin"
                record["confidence"] = 1.0
            elif action == "general_note":
                record["verification_status"] = "GENERAL_NOTE"
                record["surah"] = after.get("surah", record["surah"])
                record["ayah"] = None
                record["word"] = None
                record["word_position"] = None
                record["note_type"] = "general_page_note"
            elif action == "reject":
                record["verification_status"] = "REJECTED"
            elif action == "defer":
                record["verification_status"] = "NEEDS_REVIEW"
            record["review_date"] = dec.get("reviewed_at")
            record["reviewer_id"] = dec.get("reviewer_id")
            record["reviewer_comment"] = dec.get("reviewer_comment")
            record["edit_history"] = dec.get("history", [])

        status_counter[record["verification_status"]] += 1
        notes.append(record)

    mushaf_meta = {
        "id": "qaloon_shatibiyyah_tayyibah_nahhas",
        "title": "مصحف قالون من الشاطبية والطيبة",
        "author": "الشيخ علي بن محمد توفيق النحاس",
        "qari": "نافع المدني",
        "rawi": "قالون عن نافع",
        "tariq": ["الشاطبية", "الطيبة"],
        "ayah_numbering": "العدّ المدني (QaloonData v10 — 6214 آية)",
        "total_surahs": len(clean_surahs),
        "total_ayahs": sum(s["ayah_count"] for s in clean_surahs),
        "text_source": "مجمع الملك فهد — QaloonData v10",
        "notes_source": "1.مصحف قالون من الشاطبية والطيبة.pdf (عبر Qaloon_Delivery)",
        "pdf_reference": "1.مصحف قالون من الشاطبية والطيبة.pdf",
        "font": {
            "family": "QaloonPilot",
            "ttf_file": "fonts/qaloon.ttf",
            "woff2_file": "fonts/qaloon.woff2",
        },
        "usage_permission_note": "تم الحصول على إذن شخصي من الشيخ علي النحاس للاستخدام الرقمي داخل التطبيق فقط (وفق إفادة صاحب المشروع). لا يشمل إعادة توزيع ملفات PDF الأصلية أو البيع.",
        "scientific_approval_status": "UNAPPROVED_PILOT",
    }

    full_doc = {
        "schema_version": "1.0.0-pilot",
        "mushaf": mushaf_meta,
        "stats": {
            "total_notes": len(notes),
            "by_verification_status": dict(status_counter),
            "human_verified_count": status_counter.get("HUMAN_VERIFIED", 0),
            "possible_duplicate_count": dup_count,
        },
        "surahs": clean_surahs,
        "notes": notes,
    }

    out_dir = PILOT_ROOT / "output"
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "qaloon_full_structured.json").write_text(
        json.dumps(full_doc, ensure_ascii=False, indent=2), encoding="utf-8"
    )

    # Build diverse pilot sample covering ALL 7 required categories
    sample_notes = []
    picked_ids = set()

    def pick(predicate, limit=3):
        cnt = 0
        for r in notes:
            if r["id"] not in picked_ids and predicate(r):
                sample_notes.append(r)
                picked_ids.add(r["id"])
                cnt += 1
                if cnt >= limit:
                    break

    # 1. Auto-matched exact (word-linked, Shatibiyyah)
    pick(lambda r: r["verification_status"] == "AUTO_MATCHED" and r["match_reason"].startswith("exact") and not r["tayyiba_text"], 3)
    # 2. Auto-matched with Tayyibah green addition
    pick(lambda r: r["verification_status"] == "AUTO_MATCHED" and bool(r["tayyiba_text"]), 2)
    # 3. Auto-matched fuzzy (letters+ayah_number)
    pick(lambda r: r["verification_status"] == "AUTO_MATCHED" and "fuzzy" in r["match_reason"], 2)
    # 4. Probable match (NEEDS_REVIEW with legacy probable)
    pick(lambda r: r["legacy_status"] == "probable", 3)
    # 5. Needs review (unmatched)
    pick(lambda r: r["legacy_status"] == "needs_review", 3)
    # 6. General note
    pick(lambda r: r["verification_status"] == "GENERAL_NOTE", 3)
    # 7. Potential duplicate pair (include both IDs in a duplicate group)
    for r in notes:
        if r["possible_duplicate"] and r["note_text"]:
            for gid in r["duplicate_group_ids"]:
                match_r = next((x for x in notes if x["id"] == gid), None)
                if match_r and match_r["id"] not in picked_ids:
                    sample_notes.append(match_r)
                    picked_ids.add(match_r["id"])
            break
    # 8. Ayah-linked note without specific word (explicitly synthesize an example ONLY if none exists in raw data? No — check real data first!)
    # Check if any real note has surah+ayah without word, or footnote with ayah_kufi_in_pdf without word
    pick(lambda r: r["surah"] is not None and r["ayah_kufi_in_pdf"] is not None and not r["word"], 2)

    # Include only the surahs/ayahs referenced by sample_notes (plus Al-Fatiha & start of Al-Baqarah for multi-page Flutter display)
    sample_ayah_refs = {(1, a) for a in range(1, 8)} | {(2, a) for a in range(1, 11)}
    for r in sample_notes:
        if r["surah"] and r["ayah"]:
            sample_ayah_refs.add((r["surah"], r["ayah"]))

    sample_surahs_map = defaultdict(list)
    for s_num, a_num in sorted(sample_ayah_refs):
        txt = ayah_text_map.get((s_num, a_num))
        if txt:
            sample_surahs_map[s_num].append({"number": a_num, "text": txt})

    surah_name_map = {s["number"]: s["name"] for s in clean_surahs}
    sample_surahs = [
        {
            "number": s_num,
            "name": surah_name_map[s_num],
            "ayah_count": len(alist),
            "ayahs": alist,
        }
        for s_num, alist in sorted(sample_surahs_map.items())
    ]

    sample_status = Counter(r["verification_status"] for r in sample_notes)
    sample_doc = {
        "schema_version": "1.0.0-pilot",
        "mushaf": mushaf_meta,
        "pilot_notice": "عينة تجريبية من مصحف قالون فقط — غير معتمدة علمياً بعد. تحتوي على جميع حالات البيانات لأغراض التحقق والاختبار.",
        "stats": {
            "total_notes": len(sample_notes),
            "by_verification_status": dict(sample_status),
            "human_verified_count": sample_status.get("HUMAN_VERIFIED", 0),
            "possible_duplicate_count": sum(1 for r in sample_notes if r["possible_duplicate"]),
        },
        "surahs": sample_surahs,
        "notes": sample_notes,
    }
    (out_dir / "qaloon_pilot_sample.json").write_text(
        json.dumps(sample_doc, ensure_ascii=False, indent=2), encoding="utf-8"
    )

    # Also build enhanced review_data_pilot.js (includes the 359 unverified + 204 fuzzy auto-matched for spot-check = 563 items)
    review_dir = PILOT_ROOT / "review"
    review_dir.mkdir(parents=True, exist_ok=True)
    orig_rev_raw = (SRC_ROOT / "review/review_data.js").read_text(encoding="utf-8")
    orig_rev = json.loads(orig_rev_raw.removeprefix("window.REVIEW=").rstrip(";"))
    orig_cands = {it["id"]: it.get("candidates", []) for it in orig_rev["items"]}

    review_items = []
    for r in notes:
        if r["verification_status"] != "AUTO_MATCHED" or "fuzzy" in r["match_reason"] or r["possible_duplicate"]:
            cands = orig_cands.get(r["id"], [])
            if not cands and r["surah"] and r["ayah"]:
                cands = [f"{r['surah']}:{r['ayah']}"]
            review_items.append(
                {
                    "id": r["id"],
                    "page": r["page"],
                    "pdf_page": r["coordinates"]["pdf_page"],
                    "y": r["coordinates"]["note_y_pt"] or 100,
                    "footnote": r["coordinates"]["is_footnote"],
                    "note": r["note_text"],
                    "tayyiba": r["tayyiba_text"],
                    "prefix": r["prefix"],
                    "extracted_word": r["original_extracted"]["word_raw"],
                    "word": r["word"],
                    "ayah_kufi_in_pdf": r["ayah_kufi_in_pdf"],
                    "verification_status": r["verification_status"],
                    "legacy_status": r["legacy_status"],
                    "confidence": r["confidence"],
                    "match_reason": r["match_reason"],
                    "semantic_color": r["semantic_color"],
                    "possible_duplicate": r["possible_duplicate"],
                    "suggested": f"{r['surah']}:{r['ayah']}" if (r["surah"] and r["ayah"]) else None,
                    "candidates": cands,
                }
            )

    refmap = {f"{s}:{a}": txt for (s, a), txt in ayah_text_map.items()}
    review_payload = {
        "items": review_items,
        "ref": refmap,
        "surahs": surah_name_map,
    }
    (review_dir / "review_data_pilot.js").write_text(
        "window.REVIEW=" + json.dumps(review_payload, ensure_ascii=False) + ";",
        encoding="utf-8",
    )

    print(
        json.dumps(
            {
                "full_notes": len(notes),
                "full_status": dict(status_counter),
                "sample_notes": len(sample_notes),
                "sample_status": dict(sample_status),
                "review_items_pilot": len(review_items),
            },
            ensure_ascii=False,
            indent=2,
        )
    )


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--decisions", type=Path, default=None)
    args = ap.parse_args()
    convert(args.decisions)
