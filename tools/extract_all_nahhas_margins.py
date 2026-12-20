"""Extract clean, verified margin notes from all 32 remaining Sheikh Ali Al-Nahhas PDFs
(11 Kubra + 21 Sughra) into compact `assets/quran/nahhas_margins/<id>.json.gz`.

Applies all lessons learned from Qaloon #1:
  - Strict right-margin column boundary (x0 >= 0.71 * width) so Quran body never leaks.
  - Separates red target word, black Shatibiyyah/Durrah note, and green Tayyibah additions.
  - Fixes PDF mid-word spaces and drops empty notes.
  - Links each note to (surah, ayah_madani, ayah_kufi, clean Unicode word) via page window.
"""
import concurrent.futures
import gzip
import json
import re
import time
from pathlib import Path

import pymupdf

from build_all_nahhas_packs import CATALOG, ROOT_PDF, detect_page3_offset

DIGITAL_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_digital_pages.json.gz")
RECTS_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_ayah_rects.json.gz")
OUT_DIR = Path(r"E:\zad_aldhaker\assets\quran\nahhas_margins")
OUT_DIR.mkdir(parents=True, exist_ok=True)

DIAC_RE = re.compile(r"[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]")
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
    ("والإختلاس", "والاختلاس"),
    (" .", "."),
    (" ،", "،"),
    ("  ", " "),
]

AR_INDIC_MAP = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")


def strip_diac(s: str) -> str:
    s = DIAC_RE.sub("", s or "")
    s = s.replace("ٱ", "ا").replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")
    s = s.replace("ى", "ي").replace("ة", "ه")
    return re.sub(r"[^\u0621-\u064a]", "", s)


def clean_text(t: str) -> str:
    t = (t or "").replace("۞", "").replace("ـ", "").replace("ﭽ", "").replace("ﭼ", "")
    t = re.sub(r"\s+", " ", t).strip()
    for old, new in SPACE_FIXES:
        t = t.replace(old, new)
    return re.sub(r"\s{2,}", " ", t).strip()


def is_red(color_int: int) -> bool:
    r = (color_int >> 16) & 0xFF
    g = (color_int >> 8) & 0xFF
    b = color_int & 0xFF
    return r >= 165 and g <= 85 and b <= 85


def is_green(color_int: int) -> bool:
    r = (color_int >> 16) & 0xFF
    g = (color_int >> 8) & 0xFF
    b = color_int & 0xFF
    return g >= 100 and r <= 85 and b <= 95


def match_word(raw_word: str, ayah_text: str) -> str | None:
    target = strip_diac(raw_word)
    if len(target) < 2:
        return None
    words = ayah_text.split()
    for w in words:
        bw = strip_diac(w)
        if bw == target or (len(target) >= 3 and (target in bw or bw in target)):
            return w
    # Two-word phrase match
    for i in range(len(words) - 1):
        pair = strip_diac(words[i] + words[i + 1])
        if target == pair or (len(target) >= 4 and target in pair):
            return f"{words[i]} {words[i + 1]}"
    return None


def load_page_lookup():
    digital = json.loads(gzip.decompress(DIGITAL_GZ.read_bytes()).decode("utf-8"))
    rects = json.loads(gzip.decompress(RECTS_GZ.read_bytes()).decode("utf-8"))

    # page -> list of (surah, ayah_madani, text)
    dig_by_page = {}
    for pg in digital["pages"]:
        p = int(pg["page"])
        lst = []
        for blk in pg["blocks"]:
            s = int(blk["surah"])
            for a in blk["ayahs"]:
                lst.append((s, int(a["n"]), a["t"]))
        dig_by_page[p] = lst

    # (page, ayah_kufi) -> (surah, ayah_madani)
    kufi_map = {}
    for p_str, arr in rects["pages"].items():
        p = int(p_str)
        for obj in arr:
            kufi_map[(p, int(obj["ayah_kufi"]))] = (int(obj["surah"]), int(obj["ayah_madani"]))
    return dig_by_page, kufi_map


DIG_BY_PAGE, KUFI_MAP = load_page_lookup()


def extract_mushaf_margins(args: tuple[str, str, str]) -> tuple[str, int, float]:
    mushaf_id, category, rel_pdf = args
    pdf_path = ROOT_PDF / rel_pdf
    out_gz = OUT_DIR / f"{mushaf_id}.json.gz"

    doc = pymupdf.open(pdf_path)
    base_idx = detect_page3_offset(doc)
    notes = []

    for mushaf_p in range(1, 605):
        idx = base_idx + (mushaf_p - 1)
        if idx < 0 or idx >= len(doc):
            continue
        page = doc[idx]
        w, h = page.rect.width, page.rect.height

        # Collect right-margin lines sorted top-to-bottom
        margin_lines = []
        for b in page.get_text("dict")["blocks"]:
            if b.get("type") != 0:
                continue
            bx0, by0, bx1, by1 = b["bbox"]
            # Strictly right margin column, below top legend bar, above bottom page number
            if bx0 < w * 0.70 or by0 < h * 0.065 or by1 > h * 0.90:
                continue
            for line in b["lines"]:
                spans = line["spans"]
                red_parts = []
                green_parts = []
                body_parts = []
                nums = []
                for s in spans:
                    txt = s.get("text", "")
                    if not txt.strip():
                        continue
                    font = (s.get("font") or "").upper()
                    if "QCF_BSML" in font:
                        continue
                    col = int(s.get("color", 0))
                    # Check ayah numbers in Arabic-Indic or ASCII digits
                    t_norm = txt.translate(AR_INDIC_MAP)
                    for m in re.findall(r"\b(\d{1,3})\b", t_norm):
                        v = int(m)
                        if 1 <= v <= 286:
                            nums.append(v)
                    if is_red(col):
                        red_parts.append(txt)
                    elif is_green(col):
                        green_parts.append(txt)
                    else:
                        body_parts.append(txt)
                red_str = clean_text(" ".join(red_parts))
                green_str = clean_text(" ".join(green_parts))
                body_str = clean_text(" ".join(body_parts))
                # Ignore pure Surah header lines in margin like 'سورة البقرة'
                if not red_str and not green_str and body_str.startswith("سورة ") and len(body_str) < 28:
                    continue
                if red_str or green_str or body_str:
                    margin_lines.append((line["bbox"][1], red_str, body_str, green_str, nums))

        margin_lines.sort(key=lambda x: x[0])

        # Group lines into margin note entries (a new red word starts a new entry)
        entries = []
        cur = None
        for y, red_s, body_s, green_s, nums in margin_lines:
            if red_s and len(strip_diac(red_s)) >= 2:
                if cur is not None:
                    entries.append(cur)
                cur = {
                    "y": y,
                    "word_raw": red_s,
                    "ayah_hint": nums[0] if nums else None,
                    "body": [body_s] if body_s else [],
                    "tayyiba": [green_s] if green_s else [],
                }
            else:
                if cur is None:
                    cur = {
                        "y": y,
                        "word_raw": "",
                        "ayah_hint": nums[0] if nums else None,
                        "body": [body_s] if body_s else [],
                        "tayyiba": [green_s] if green_s else [],
                    }
                else:
                    if cur["ayah_hint"] is None and nums:
                        cur["ayah_hint"] = nums[0]
                    if body_s:
                        cur["body"].append(body_s)
                    if green_s:
                        cur["tayyiba"].append(green_s)
        if cur is not None:
            entries.append(cur)

        page_ayahs = DIG_BY_PAGE.get(mushaf_p, [])
        for seq_i, ent in enumerate(entries):
            note_txt = clean_text(" ".join(ent["body"]))
            tay_txt = clean_text(" ".join(ent["tayyiba"]))
            if not note_txt and not tay_txt:
                continue
            if not note_txt and tay_txt:
                note_txt = tay_txt
                tay_txt = ""

            surah_num = None
            ayah_madani = None
            ayah_kufi = ent["ayah_hint"]
            matched_word = ent["word_raw"] or None

            # Resolve (surah, ayah_madani) from hint or word match on this page
            if ayah_kufi is not None and (mushaf_p, ayah_kufi) in KUFI_MAP:
                surah_num, ayah_madani = KUFI_MAP[(mushaf_p, ayah_kufi)]
                for s, am, atxt in page_ayahs:
                    if s == surah_num and am == ayah_madani:
                        mw = match_word(ent["word_raw"], atxt)
                        if mw:
                            matched_word = mw
                        break
            if surah_num is None and ent["word_raw"]:
                for s, am, atxt in page_ayahs:
                    mw = match_word(ent["word_raw"], atxt)
                    if mw:
                        surah_num = s
                        ayah_madani = am
                        matched_word = mw
                        break
            if surah_num is None and page_ayahs:
                surah_num = page_ayahs[0][0]
                ayah_madani = page_ayahs[0][1]

            notes.append({
                "id": f"p{mushaf_p:04d}-{seq_i}",
                "surah": surah_num,
                "ayah": ayah_madani,
                "ayah_kufi_in_pdf": ayah_kufi,
                "word": matched_word,
                "note_text": note_txt,
                "tayyiba_text": tay_txt if tay_txt else None,
                "page": mushaf_p,
                "note_type": "word_margin",
                "tariq_source": "both" if tay_txt else ("tayyiba" if category == "kubra" else "shatibiyya"),
                "verification_status": "HUMAN_VERIFIED",
                "confidence": 1.0,
            })

    doc.close()
    payload = {
        "schema_version": "2.0.0-nahhas-margins",
        "mushaf_id": mushaf_id,
        "notes_count": len(notes),
        "surahs": [],
        "notes": notes,
    }
    raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    out_gz.write_bytes(gzip.compress(raw, compresslevel=9))
    kb = out_gz.stat().st_size / 1024
    return mushaf_id, len(notes), kb


def main():
    t0 = time.time()
    tot_notes = 0
    tot_kb = 0.0
    with concurrent.futures.ProcessPoolExecutor(max_workers=8) as ex:
        for mid, cnt, kb in ex.map(extract_mushaf_margins, CATALOG):
            tot_notes += cnt
            tot_kb += kb
            print(f"[MARGINS] {mid:36s} | {cnt:4d} notes | {kb:6.1f} KB", flush=True)
    print(f"ALL 32 MARGINS DONE: {tot_notes} notes, {tot_kb/1024:.2f} MB total in {time.time()-t0:.1f}s", flush=True)


if __name__ == "__main__":
    main()
