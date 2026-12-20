"""Clean & repair Section 3 Qaloon margin notes against the authoritative PDF.

Fixes:
  1. Strips leaked Quran-body fragments before 'قالون' (e.g., 'بِأ قالون', 'مُّ قالون',
     '۞ له ي سَ قالون', 'معاً لَه ـ قالون', 'أ قالون', etc.).
  2. Fixes PDF glyph-extraction mid-word spaces ('الم ضمومة', 'القلق لة', 'بإب دال', etc.).
  3. Recovers missing surah/ayah/word for unlinked notes (e.g., p0007-0 -> 2:29 'إِنِّي'
     on Mushaf Page 6) using PDF red-bracket extraction + Kufi->Madani rects alignment.
  4. Removes 62 empty-text orphan notes so no blank margin cards render.
  5. Rebuilds note_ids & footnote_ids in nahhas_qaloon_digital_pages.json.gz cleanly.
"""
import gzip
import json
import re
from collections import defaultdict
from pathlib import Path

import pymupdf

PDF_PATH = Path(r"E:\مصاحف القراءات الصغرى والكبرى\1.مصحف قالون من الشاطبية والطيبة.pdf")
NAHHAS_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_shatibiyyah_tayyibah.json.gz")
DIGITAL_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_digital_pages.json.gz")
RECTS_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_ayah_rects.json.gz")

DIAC_RE = re.compile(r"[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]")
VALID_PREFIX_WORDS = (
    "معا", "معاً", "كله", "كلها", "كلاهما", "الثاني", "الأول", "الأولى",
    "الثانية", "وقفا", "وقفاً", "وصلا", "وصلاً", "قرأ", "وقرأ", "يقرأ",
    "وفي", "في", "عند", "أما", "فإن", "إذا", "هنا", "ملحوظة", "ملاحظة", "تنبيه",
)

SPACE_FIXES = [
    ("الم ضمومة", "المضمومة"),
    ("القلق لة", "القلقلة"),
    ("بإب دال", "بإبدال"),
    ("أ بدل", "أبدل"),
    ("يس تحب", "يستحب"),
    ("نس به", "نسبه"),
    ("ال وىل", "الأولى"),
    ("اهلمزة", "الهمزة"),
    ("املد", "المد"),
    ("القرص", "القصر"),
    ("الإخفاء", "الإخفاء"),
    ("والإختلاس", "والاختلاس"),
    (" .", "."),
    (" ،", "،"),
    ("  ", " "),
]


def strip_diac(s: str) -> str:
    s = DIAC_RE.sub("", s or "")
    s = s.replace("ٱ", "ا").replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")
    s = s.replace("ى", "ي").replace("ة", "ه")
    return re.sub(r"[^\u0621-\u064a]", "", s)


def clean_note_text(text: str) -> str:
    if not text:
        return ""
    t = text.strip()
    # Fix embedded '184 ﭽ ... ﭼ ...' leftovers
    t = re.sub(r"^\d+\s*ﭽ[^ﭼ]*ﭼ\s*", "", t)
    t = t.replace("۞", "").replace("ـ", "").strip()

    # Clean leaked Quran-body fragments before 'قالون'
    idx = t.find("قالون")
    if idx > 0:
        before = t[:idx].strip()
        after = t[idx:].strip()
        # Keep valid Arabic prefixes like 'معا.', 'كله.', 'وقفا', etc.
        kept = []
        for tok in before.split():
            bare = tok.strip(".,،:;")
            if any(bare.startswith(vp) for vp in VALID_PREFIX_WORDS):
                kept.append(tok)
        if kept:
            t = f"{' '.join(kept)} {after}"
        else:
            # Check if 'before' was a genuine Arabic clause (no Quranic harakat, > 12 chars)
            has_harakat = bool(re.search(r"[\u064b-\u0652\u0670\u06df\u06e1]", before))
            if not has_harakat and len(before) > 12:
                t = f"{before} {after}"
            else:
                t = after

    for old, new in SPACE_FIXES:
        t = t.replace(old, new)
    t = re.sub(r"\s{2,}", " ", t).strip()
    return t


def extract_pdf_margin_words(doc) -> dict[tuple[int, int], list[str]]:
    """Map (pdf_page_1based, ayah_kufi) -> list of red bracketed raw strings in right margin."""
    out = defaultdict(list)
    for p_idx in range(2, len(doc)):
        page = doc[p_idx]
        w = page.rect.width
        for b in page.get_text("dict")["blocks"]:
            if b.get("type") != 0 or b["bbox"][0] <= w * 0.62:
                continue
            for line in b["lines"]:
                spans = line["spans"]
                full = "".join(s["text"] for s in spans)
                m_num = re.search(r"(\d{1,3})", full)
                red_txt = "".join(
                    s["text"]
                    for s in spans
                    if ((s["color"] >> 16) & 0xFF) >= 180
                    and ((s["color"] >> 8) & 0xFF) <= 60
                    and (s["color"] & 0xFF) <= 60
                    and s["font"] != "QCF_BSML"
                ).strip()
                if m_num and red_txt:
                    out[(p_idx + 1, int(m_num.group(1)))].append(red_txt)
    return out


def match_word_in_ayah(raw_word: str, ayah_text: str) -> str | None:
    target = strip_diac(raw_word)
    if not target:
        return None
    words = ayah_text.split()
    best = None
    best_score = 0
    for w in words:
        sw = strip_diac(w)
        if not sw:
            continue
        if sw == target:
            return w
        if target in sw or sw in target:
            score = min(len(target), len(sw)) / max(len(target), len(sw))
            if score > best_score and score >= 0.5:
                best_score = score
                best = w
    return best


def main():
    nahhas = json.loads(gzip.decompress(NAHHAS_GZ.read_bytes()).decode("utf-8"))
    digital = json.loads(gzip.decompress(DIGITAL_GZ.read_bytes()).decode("utf-8"))
    rects = json.loads(gzip.decompress(RECTS_GZ.read_bytes()).decode("utf-8"))

    # Build (mushaf_page, kufi) -> (surah, ayah_madani) from rects
    kufi_to_madani = {}
    for p_str, objs in rects["pages"].items():
        p = int(p_str)
        for o in objs:
            kufi_to_madani[(p, int(o["ayah_kufi"]))] = (int(o["surah"]), int(o["ayah_madani"]))

    # Build (surah, ayah_madani) -> (mushaf_page, ayah_text) from digital
    ayah_lookup = {}
    for pg in digital["pages"]:
        p = int(pg["page"])
        for blk in pg["blocks"]:
            s = int(blk["surah"])
            for a in blk["ayahs"]:
                ayah_lookup[(s, int(a["n"]))] = (p, a.get("t") or a.get("text") or "")

    doc = pymupdf.open(str(PDF_PATH))
    pdf_words = extract_pdf_margin_words(doc)
    doc.close()

    cleaned_notes = []
    stats = defaultdict(int)

    for n in nahhas["notes"]:
        old_t = (n.get("note_text") or "").strip()
        old_tay = (n.get("tayyiba_text") or "").strip()
        if not old_t and not old_tay:
            stats["removed_empty"] += 1
            continue

        # Recover embedded '184 ﭽ word ﭼ text' if present
        m_emb = re.match(r"^(\d{1,3})\s*ﭽ([^ﭼ]+)ﭼ\s*(.*)", old_t)
        emb_word = None
        if m_emb:
            if not n.get("ayah_kufi_in_pdf"):
                n["ayah_kufi_in_pdf"] = int(m_emb.group(1))
            emb_word = m_emb.group(2).strip()
            old_t = m_emb.group(3).strip()

        new_t = clean_note_text(old_t)
        new_tay = clean_note_text(old_tay) if old_tay else None
        if new_t != (n.get("note_text") or "").strip():
            stats["text_cleaned"] += 1
        n["note_text"] = new_t
        if new_tay:
            n["tayyiba_text"] = new_tay

        # Recover missing surah/ayah/word for unlinked notes
        pdf_p = int(n["id"][1:5]) if n["id"].startswith("p") and n["id"][1:5].isdigit() else None
        mushaf_p = int(n.get("page") or 0)
        kufi = n.get("ayah_kufi_in_pdf")
        if (n.get("ayah") is None or n.get("surah") is None) and kufi:
            for cand_p in (mushaf_p, (pdf_p - 1) if pdf_p else 0, (pdf_p - 2) if pdf_p else 0):
                hit = kufi_to_madani.get((cand_p, int(kufi)))
                if hit:
                    n["surah"], n["ayah"] = hit
                    n["note_type"] = "word_margin"
                    stats["relinked_ayah"] += 1
                    break

        if not n.get("word") and n.get("surah") and n.get("ayah"):
            ayah_info = ayah_lookup.get((int(n["surah"]), int(n["ayah"])))
            if ayah_info:
                _, ayah_text = ayah_info
                raw_cands = []
                if emb_word:
                    raw_cands.append(emb_word)
                if pdf_p and kufi:
                    raw_cands.extend(pdf_words.get((pdf_p, int(kufi)), []))
                for rc in raw_cands:
                    matched = match_word_in_ayah(rc, ayah_text)
                    if matched:
                        n["word"] = matched
                        stats["recovered_word"] += 1
                        break

        cleaned_notes.append(n)

    nahhas["notes"] = cleaned_notes

    # Rebuild note_ids & footnote_ids in digital pages cleanly (no duplicates, no orphans)
    valid_ids = {n["id"] for n in cleaned_notes}
    by_surah_ayah = defaultdict(list)
    by_page_general = defaultdict(list)
    for n in cleaned_notes:
        if n.get("surah") and n.get("ayah"):
            by_surah_ayah[(int(n["surah"]), int(n["ayah"]))].append(n["id"])
        else:
            p = int(n.get("page") or 1)
            by_page_general[p].append(n["id"])

    for pg in digital["pages"]:
        p = int(pg["page"])
        assigned = set()
        for blk in pg["blocks"]:
            s = int(blk["surah"])
            for a in blk["ayahs"]:
                ids = by_surah_ayah.get((s, int(a["n"])), [])
                a["note_ids"] = ids
                assigned.update(ids)
        # Keep only genuine unlinked general notes for this page (not already on an ayah)
        pg["footnote_ids"] = [
            nid for nid in by_page_general.get(p, [])
            if nid in valid_ids and nid not in assigned
        ]

    with gzip.open(NAHHAS_GZ, "wb", compresslevel=9) as f:
        f.write(json.dumps(nahhas, ensure_ascii=False, separators=(",", ":")).encode("utf-8"))
    with gzip.open(DIGITAL_GZ, "wb", compresslevel=9) as f:
        f.write(json.dumps(digital, ensure_ascii=False, separators=(",", ":")).encode("utf-8"))

    print("CLEAN_STATS:", dict(stats), "final_notes=", len(cleaned_notes))

    # Verify Page 6 (Al-Baqarah 30..37)
    p6 = digital["pages"][5]
    notes_map = {n["id"]: n for n in cleaned_notes}
    print("\n=== VERIFY PAGE 6 AFTER CLEAN ===")
    print("p6 footnotes:", p6["footnote_ids"])
    for blk in p6["blocks"]:
        for a in blk["ayahs"]:
            for nid in a["note_ids"]:
                n = notes_map[nid]
                print(f"  {blk['surah']}:{a['n']} (k={n.get('ayah_kufi_in_pdf')}) [{nid}] word={repr(n.get('word'))} text={repr(n.get('note_text'))}")


if __name__ == "__main__":
    main()
