"""Task 28 Stage 2: Convert all 605 pages of Qaloon PDF to high-clarity WebP
and generate the authoritative PDF-page / Surah / Ayah / Margin-Hitbox index.
"""
import concurrent.futures
import gzip
import io
import json
import sys
import time
from pathlib import Path

import pymupdf
from PIL import Image

PDF_PATH = Path(r"E:\مصاحف القراءات الصغرى والكبرى\1.مصحف قالون من الشاطبية والطيبة.pdf")
QALOON_TOOLS = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery\tools")
M1_PATH = QALOON_TOOLS / "work/m1_extracted.json"
STRUCTURED_PATH = Path(r"E:\zad_aldhaker\tools\ali_alnahhas_pilot\output\qaloon_full_structured.json")

OUT_PAGES_DIR = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_pages")
OUT_INDEX_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_page_index.json.gz")

DPI = 180
WEBP_QUALITY = 78
WEBP_METHOD = 5


def render_chunk(page_indices: list[int]) -> tuple[int, int]:
    doc = pymupdf.open(PDF_PATH)
    total_bytes = 0
    for idx in page_indices:
        out_file = OUT_PAGES_DIR / f"p{idx + 1:04d}.webp"
        if out_file.exists() and out_file.stat().st_size > 2000:
            total_bytes += out_file.stat().st_size
            continue
        pix = doc[idx].get_pixmap(dpi=DPI, alpha=False)
        img = Image.frombytes("RGB", [pix.width, pix.height], pix.samples)
        buf = io.BytesIO()
        img.save(buf, format="WEBP", quality=WEBP_QUALITY, method=WEBP_METHOD)
        data = buf.getvalue()
        out_file.write_bytes(data)
        total_bytes += len(data)
    doc.close()
    return len(page_indices), total_bytes


def build_page_index():
    sys.path.insert(0, str(QALOON_TOOLS))
    from build_text_json import assign_surahs
    from quran_pdf_extract import SURAHS

    m1 = json.loads(M1_PATH.read_text(encoding="utf-8"))
    structured = json.loads(STRUCTURED_PATH.read_text(encoding="utf-8"))
    notes_by_id = {n["id"]: n for n in structured["notes"]}

    # Assign Kufi Surah/Ayah ranges across pages 3..605 using existing audited logic
    body_pages = [p for p in m1["pages"] if p["pdf_page"] > 2]
    assign_surahs(body_pages)

    pages_out = []
    surah_first_page = {}
    surah_last_page = {}
    # Also track ayah -> pdf_page for each surah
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

        # Build interactive hitboxes for every margin/footnote on this PDF page
        combined = p.get("notes", []) + p.get("footnotes", [])
        hitboxes = []
        for k, raw in enumerate(combined):
            nid = f"p{pdf_page:04d}-{k}"
            linked = notes_by_id.get(nid)
            y_pt = float(raw.get("y") or 100.0)
            is_foot = bool(raw.get("footnote", False))
            # Normalized interactive zone matching Qaloon_Delivery layout geometry:
            # Side margin column sits at x >= 0.69 * W (right side of PDF page),
            # Footnotes sit across bottom (x=0.04..0.96, y >= 0.79 * H).
            top_pct = round(max(0.0, (y_pt - 14.0) / h), 4)
            height_pct = round(min(0.08, 34.0 / h), 4)
            left_pct = 0.04 if is_foot else 0.68
            width_pct = 0.92 if is_foot else 0.30

            hitboxes.append(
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
                "hitboxes": hitboxes,
            }
        )

    surahs_index = []
    for s in structured["surahs"]:
        s_num = s["number"]
        # Store compact ayah->pdf_page transitions (only ayahs where page changes)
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
        "schema_version": "2.0.0-original-layout",
        "pdf_total_pages": len(pages_out),
        "page_asset_pattern": "assets/quran/nahhas_qaloon_pages/p{pdf_page:04d}.webp",
        "render_dpi": DPI,
        "webp_quality": WEBP_QUALITY,
        "pages": pages_out,
        "surahs": surahs_index,
    }
    raw_bytes = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(OUT_INDEX_GZ, "wb", compresslevel=9) as f:
        f.write(raw_bytes)
    print(
        f"PAGE_INDEX_BUILT: pages={len(pages_out)} surahs={len(surahs_index)} "
        f"hitboxes={sum(len(p['hitboxes']) for p in pages_out)} "
        f"raw={len(raw_bytes):,}B gz={OUT_INDEX_GZ.stat().st_size:,}B"
    )


def main():
    t0 = time.time()
    OUT_PAGES_DIR.mkdir(parents=True, exist_ok=True)
    doc = pymupdf.open(PDF_PATH)
    n = len(doc)
    doc.close()

    workers = 6
    chunks = [list(range(i, n, workers)) for i in range(workers)]
    total_pages, total_bytes = 0, 0
    with concurrent.futures.ProcessPoolExecutor(max_workers=workers) as ex:
        for cnt, b in ex.map(render_chunk, chunks):
            total_pages += cnt
            total_bytes += b

    dt = time.time() - t0
    print(
        f"WEBP_CONVERSION_DONE: pages={total_pages} total_bytes={total_bytes:,} "
        f"({total_bytes / 1024 / 1024:.2f} MB) elapsed={dt:.1f}s"
    )
    build_page_index()


if __name__ == "__main__":
    main()
