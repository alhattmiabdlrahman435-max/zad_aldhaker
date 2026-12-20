"""Task 29 Stage 3: Update ONLY nahhas_qaloon_page_index.json.gz with verified
ayah_markers hitboxes (strictly Ayah-number markers, zero WebP modifications).
"""
import gzip
import json
import sys
from pathlib import Path

QALOON_TOOLS = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery\tools")
M1_PATH = QALOON_TOOLS / "work/m1_extracted.json"
STRUCTURED_PATH = Path(r"E:\zad_aldhaker\tools\ali_alnahhas_pilot\output\qaloon_full_structured.json")
OUT_INDEX_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_page_index.json.gz")

sys.path.insert(0, str(QALOON_TOOLS))
from build_text_json import KUFI, assign_surahs, reading_order


def main():
    m1 = json.loads(M1_PATH.read_text(encoding="utf-8"))
    structured = json.loads(STRUCTURED_PATH.read_text(encoding="utf-8"))
    notes_by_id = {n["id"]: n for n in structured["notes"]}

    body_pages = [p for p in m1["pages"] if p["pdf_page"] > 2]
    assign_surahs(body_pages)

    # Assign verified (surah, ayah, bbox) strictly to valid ayah_markers in reading order
    cur_s, last_a = 1, 0
    ayah_hitboxes_by_page = {}
    seen_ayahs = set()
    overlap_avoided = 0

    for p in body_pages:
        pdf_page = p["pdf_page"]
        w, h = float(p["size"][0]), float(p["size"][1])
        page_hbs = []
        for m in reading_order(p.get("ayah_markers", [])):
            bb = m.get("bbox")
            a = m.get("ayah")
            if not bb or len(bb) != 4 or a is None:
                continue
            x0, y0, x1, y1 = [float(v) for v in bb]
            if not (0 <= x0 < x1 <= w + 2 and 0 <= y0 < y1 <= h + 2):
                continue

            if a == last_a + 1:
                pass
            elif a == 1 and last_a == KUFI[cur_s - 1] and cur_s < 114:
                cur_s += 1
            elif cur_s < 114 and a == 1 and last_a >= KUFI[cur_s - 1] - 1:
                cur_s += 1
            else:
                if a <= last_a:
                    continue
            last_a = a
            if (cur_s, a) in seen_ayahs:
                continue
            seen_ayahs.add((cur_s, a))

            # Normalize tight around the ayah-number badge; clip strictly left of margin column (0.700)
            left_pct = max(0.0, x0 / w)
            right_pct = min(0.700, x1 / w)
            if x1 / w > 0.700:
                overlap_avoided += 1
            if right_pct <= left_pct:
                left_pct = max(0.0, right_pct - 0.04)
            top_pct = max(0.0, y0 / h)
            height_pct = min(1.0 - top_pct, (y1 - y0) / h)

            page_hbs.append(
                {
                    "surah": cur_s,
                    "ayah": a,
                    "left_pct": round(left_pct, 4),
                    "top_pct": round(top_pct, 4),
                    "width_pct": round(right_pct - left_pct, 4),
                    "height_pct": round(height_pct, 4),
                }
            )
        ayah_hitboxes_by_page[pdf_page] = page_hbs

    pages_out = []
    surah_first_page = {}
    surah_last_page = {}
    surah_ayah_pages = {}

    for p in m1["pages"]:
        pdf_page = p["pdf_page"]
        w, h = float(p["size"][0]), float(p["size"][1])
        rng = p.get("range")
        if rng:
            s0, a0, s1, a1 = rng
            for s in range(s0, s1 + 1):
                surah_first_page.setdefault(s, pdf_page)
                surah_last_page[s] = pdf_page
            for s_num, a_num in p.get("ayat", []):
                surah_ayah_pages.setdefault(s_num, {})[a_num] = pdf_page

        combined = p.get("notes", []) + p.get("footnotes", [])
        margin_hitboxes = []
        for k, raw in enumerate(combined):
            nid = f"p{pdf_page:04d}-{k}"
            linked = notes_by_id.get(nid)
            y_pt = float(raw.get("y") or 100.0)
            is_foot = bool(raw.get("footnote", False))
            top_pct = round(max(0.0, (y_pt - 14.0) / h), 4)
            height_pct = round(min(0.08, 34.0 / h), 4)
            # Side margin strictly starts at 0.705 (zero overlap with ayah_hitboxes <= 0.700)
            left_pct = 0.04 if is_foot else 0.705
            width_pct = 0.92 if is_foot else 0.275

            margin_hitboxes.append(
                {
                    "id": nid,
                    "pdf_page": pdf_page,
                    "is_footnote": is_foot,
                    "y_pt": round(y_pt, 1),
                    "left_pct": left_pct,
                    "top_pct": top_pct,
                    "width_pct": width_pct,
                    "height_pct": height_pct,
                    "linked": linked is not None,
                    "verification_status": linked["verification_status"] if linked else "EXTRACTED",
                }
            )

        pages_out.append(
            {
                "pdf_page": pdf_page,
                "printed_page": p.get("printed_page"),
                "is_intro": pdf_page <= 2,
                "width_pt": round(w, 1),
                "height_pt": round(h, 1),
                "range": rng,
                "surah_starts": [s["surah"] for s in p.get("surah_starts", [])],
                "highlight_count": len(p.get("highlights", [])),
                "margin_count": len(p.get("notes", [])),
                "footnote_count": len(p.get("footnotes", [])),
                "hitboxes": margin_hitboxes,
                "ayah_hitboxes": ayah_hitboxes_by_page.get(pdf_page, []),
            }
        )

    surahs_index = []
    for s in structured["surahs"]:
        s_num = s["number"]
        amap = surah_ayah_pages.get(s_num, {})
        first_p = surah_first_page.get(s_num, 3)
        last_p = surah_last_page.get(s_num, first_p)
        surahs_index.append(
            {
                "number": s_num,
                "name": s["name"],
                "ayah_count": s["ayah_count"],
                "first_pdf_page": first_p,
                "last_pdf_page": last_p,
                "ayah_pages": {str(k): v for k, v in sorted(amap.items())},
            }
        )

    payload = {
        "schema_version": "2.1.0-ayah-markers",
        "pdf_total_pages": len(pages_out),
        "page_asset_pattern": "assets/quran/nahhas_qaloon_pages/p{pdf_page:04d}.webp",
        "render_dpi": 180,
        "webp_quality": 78,
        "pages": pages_out,
        "surahs": surahs_index,
    }
    raw_bytes = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(OUT_INDEX_GZ, "wb", compresslevel=9) as f:
        f.write(raw_bytes)

    total_ayah_hbs = sum(len(p["ayah_hitboxes"]) for p in pages_out)
    print(
        f"TASK29_INDEX_DONE: pages={len(pages_out)} margin_hbs={sum(len(p['hitboxes']) for p in pages_out)} "
        f"ayah_hbs={total_ayah_hbs} overlap_clipped={overlap_avoided} "
        f"raw={len(raw_bytes):,}B gz={OUT_INDEX_GZ.stat().st_size:,}B"
    )


if __name__ == "__main__":
    main()
