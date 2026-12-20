"""Batch builder for all 32 remaining Sheikh Ali Al-Nahhas Mushafs (11 Kubra + 21 Sughra).

For each PDF:
  1. Auto-detects page offset (so Mushaf page 3 aligns with Al-Baqarah 6 / 'إن الذين كفروا').
  2. Extracts per-page normalized Quran body rectangle (bx0, by0, bx1, by1) for accurate
     Multi-rect Ayah Object overlay alignment.
  3. Renders 604 pages at 130 DPI -> 32-color quantized lossless WebP (~18-22 MB/Mushaf).
  4. Packages page001.webp..page604.webp + meta.json into build/nahhas_packs/<id>.zip.
  5. Resumable: skips any zip that already exists and passes 604-page integrity check.
"""
import concurrent.futures
import io
import json
import sys
import time
import zipfile
from pathlib import Path

import pymupdf
from PIL import Image

ROOT_PDF = Path(r"E:\مصاحف القراءات الصغرى والكبرى")
OUT_DIR = Path(r"E:\zad_aldhaker\build\nahhas_packs")
OUT_DIR.mkdir(parents=True, exist_ok=True)

DPI = 130
COLORS_TEXT = 32
COLORS_DECOR = 64

# 11 remaining Kubra (01 Qaloon is already live) + 21 Sughra = 32 Mushafs
CATALOG = [
    # === KUBRA (02..12) ===
    ("kubra_02_warsh_azraq", "kubra", "02_القراءات_العشر_الكبرى/02 - مصحف ورش طريق الأزرق من الطيبة.pdf"),
    ("kubra_03_asbahani_tayyibah", "kubra", "02_القراءات_العشر_الكبرى/03 - مصحف الأصبهاني عن ورش من الطيبة.pdf"),
    ("kubra_04_asbahani_misbah", "kubra", "02_القراءات_العشر_الكبرى/04 - مصحف الاصبهاني عن ورش من المصباح.pdf"),
    ("kubra_05_asbahani_tajrid", "kubra", "02_القراءات_العشر_الكبرى/05 - مصحف الأصبهاني عن ورش من التجريد.pdf"),
    ("kubra_06_ibn_kathir_tayyibah", "kubra", "02_القراءات_العشر_الكبرى/06 - مصحف ابن كثير من الشاطبية والطيبة.pdf"),
    ("kubra_07_abu_jafar_tayyibah", "kubra", "02_القراءات_العشر_الكبرى/07 - مصحف أبو جعفر من الدرة والشاطبية.pdf"),
    ("kubra_08_khalaf_sakt_tayyibah", "kubra", "02_القراءات_العشر_الكبرى/08 - مصحف خلف العاشر بالسكت من الدرة والطيبة.pdf"),
    ("kubra_09_ashab_sila_tayyibah", "kubra", "02_القراءات_العشر_الكبرى/09 - مصحف أصحاب الصلة من الشاطبية والدرة والطيبة.pdf"),
    ("kubra_10_basriyan_tayyibah", "kubra", "02_القراءات_العشر_الكبرى/10 - مصحف البصريين من الطيبة.pdf"),
    ("kubra_11_asim_ibn_amir_tayyibah", "kubra", "02_القراءات_العشر_الكبرى/11 - مصحف عاصم وابن عامر من الطيبة.pdf"),
    ("kubra_12_alashab_tayyibah", "kubra", "02_القراءات_العشر_الكبرى/12 - مصحف الأصحاب من الطيبة.pdf"),
    # === SUGHRA (01..21) ===
    ("sughra_01_qaloon_shatibiyyah", "sughra", "01_القراءات_العشر_الصغرى/01 - مصحف قالون من الشاطبية.pdf"),
    ("sughra_02_qaloon_rasm", "sughra", "01_القراءات_العشر_الصغرى/02 - مصحف قالون من الشاطبية برسم الكلمة في النص.pdf"),
    ("sughra_03_qaloon_qasr", "sughra", "01_القراءات_العشر_الصغرى/03 - مصحف قالون برسم الكلمة بقصر المنفصل.pdf"),
    ("sughra_04_warsh_shatibiyyah", "sughra", "01_القراءات_العشر_الصغرى/04 - مصحف ورش من الشاطبية.pdf"),
    ("sughra_05_ibn_kathir_shatibiyyah", "sughra", "01_القراءات_العشر_الصغرى/05 - مصحف ابن كثير من الشاطبية.pdf"),
    ("sughra_06_abu_amr_shatibiyyah", "sughra", "01_القراءات_العشر_الصغرى/06 - مصحف أبي عمرو من الشاطبية.pdf"),
    ("sughra_07_ibn_amir_shatibiyyah", "sughra", "01_القراءات_العشر_الصغرى/07 - مصحف ابن عامر من الشاطبية.pdf"),
    ("sughra_08_shubah_shatibiyyah", "sughra", "01_القراءات_العشر_الصغرى/08 - مصحف رواية الإمام شعبة من الشاطبية.pdf"),
    ("sughra_09_hamzah_shatibiyyah", "sughra", "01_القراءات_العشر_الصغرى/09 - مصحف حمزة من الشاطبية.pdf"),
    ("sughra_10_kisai_shatibiyyah", "sughra", "01_القراءات_العشر_الصغرى/10 - مصحف الكسائي من الشاطبية.pdf"),
    ("sughra_11_abu_jafar_durrah", "sughra", "01_القراءات_العشر_الصغرى/11 - مصحف أبو جعفر من الدرة.pdf"),
    ("sughra_12_yaqub_durrah", "sughra", "01_القراءات_العشر_الصغرى/12 - مصحف يعقوب الحضرمي من الدرة.pdf"),
    ("sughra_13_khalaf_durrah", "sughra", "01_القراءات_العشر_الصغرى/13 - مصحف خلف العاشر من الدرة.pdf"),
    ("sughra_14_ashab_sila", "sughra", "01_القراءات_العشر_الصغرى/14 - مصحف أصحاب الصلة.pdf"),
    ("sughra_15_ashab_sila_qaloon", "sughra", "01_القراءات_العشر_الصغرى/15 - مصحف أصحاب الصلة من الشاطبية والدرة على نص قالون.pdf"),
    ("sughra_16_ashab_qasr_qaloon", "sughra", "01_القراءات_العشر_الصغرى/16 - مصحف أصحاب القصر من الشاطبية والدرة على نص قالون.pdf"),
    ("sughra_17_ashab_tawasut_hafs", "sughra", "01_القراءات_العشر_الصغرى/17 - مصحف أصحاب التوسط على نص حفص.pdf"),
    ("sughra_18_asim_ibn_amir_shatibiyyah", "sughra", "01_القراءات_العشر_الصغرى/18 - مصحف عاصم وابن عامر من الشاطبية.pdf"),
    ("sughra_19_basriyan_sughra", "sughra", "01_القراءات_العشر_الصغرى/19 - مصحف البصريين من الشاطبية والدرة.pdf"),
    ("sughra_20_kisai_khalaf_sughra", "sughra", "01_القراءات_العشر_الصغرى/20 - مصحف الكسائي وخلف العاشر من الشاطبية والدرة.pdf"),
    ("sughra_21_alashab_sughra", "sughra", "01_القراءات_العشر_الصغرى/21 - مصحف الأصحاب من الشاطبية والدرة.pdf"),
]


def is_valid_zip(zip_path: Path) -> bool:
    if not zip_path.exists() or zip_path.stat().st_size < 1_000_000:
        return False
    try:
        with zipfile.ZipFile(zip_path, "r") as zf:
            names = set(zf.namelist())
            return "meta.json" in names and "page001.webp" in names and "page604.webp" in names
    except Exception:
        return False


def detect_page3_offset(doc: pymupdf.Document) -> int:
    """Return 0-based PDF index corresponding to Mushaf Page 1.
    For standard 605-page PDFs (cover=0, page1=1, page2=2, page3=3), returns 1.
    For 606-page PDFs (cover=0, extra_intro=1, page1=2...), returns 2.
    """
    n = len(doc)
    if n == 605:
        return 1
    if n == 606:
        # Check if idx 4 has page 3 ('كفروا' / 'ختم')
        txt4 = doc[4].get_text("text")
        if "كفر" in txt4 or "ختم" in txt4 or "يؤمن" in txt4:
            return 2
    return max(0, n - 604)


def extract_body_box(page: pymupdf.Page) -> list[float]:
    w, h = page.rect.width, page.rect.height
    minx, miny, maxx, maxy = w, h, 0.0, 0.0
    for b in page.get_text("dict")["blocks"]:
        if b.get("type") != 0:
            continue
        bx0, by0, bx1, by1 = b["bbox"]
        # Quran body sits in the left ~72% of the page, between top legend and bottom footer
        if bx1 < w * 0.74 and by0 > h * 0.055 and by1 < h * 0.80:
            if bx0 < minx:
                minx = bx0
            if by0 < miny:
                miny = by0
            if bx1 > maxx:
                maxx = bx1
            if by1 > maxy:
                maxy = by1
    if maxx <= minx + w * 0.25 or maxy <= miny + h * 0.25:
        return [0.05, 0.09, 0.65, 0.66]
    return [
        round(minx / w, 4),
        round(miny / h, 4),
        round((maxx - minx) / w, 4),
        round((maxy - miny) / h, 4),
    ]


def _render_worker(args: tuple[str, list[tuple[int, int]]]) -> list[tuple[int, bytes, list[float]]]:
    pdf_str, page_pairs = args
    doc = pymupdf.open(pdf_str)
    out = []
    for mushaf_p, pdf_idx in page_pairs:
        idx = min(max(pdf_idx, 0), len(doc) - 1)
        pg = doc[idx]
        bbox = extract_body_box(pg)
        pix = pg.get_pixmap(dpi=DPI, alpha=False)
        im = Image.frombytes("RGB", [pix.width, pix.height], pix.samples)
        colors = COLORS_DECOR if mushaf_p <= 2 else COLORS_TEXT
        q = im.quantize(colors=colors, method=Image.Quantize.FASTOCTREE).convert("RGB")
        buf = io.BytesIO()
        q.save(buf, format="WEBP", lossless=True, method=4)
        out.append((mushaf_p, buf.getvalue(), bbox))
    doc.close()
    return out


def build_pack(mushaf_id: str, category: str, rel_pdf: str) -> dict:
    pdf_path = ROOT_PDF / rel_pdf
    zip_path = OUT_DIR / f"{mushaf_id}.zip"
    if not pdf_path.exists():
        raise FileNotFoundError(f"Missing PDF: {pdf_path}")

    if is_valid_zip(zip_path):
        size_mb = zip_path.stat().st_size / (1024 * 1024)
        print(f"[SKIP] {mushaf_id} already valid ({size_mb:.2f} MB)", flush=True)
        return {"id": mushaf_id, "category": category, "zip": str(zip_path), "size_bytes": zip_path.stat().st_size}

    t0 = time.time()
    doc = pymupdf.open(pdf_path)
    base_idx = detect_page3_offset(doc)
    rect = doc[min(base_idx + 2, len(doc) - 1)].rect
    aspect = round(rect.width / rect.height, 4)
    doc.close()

    # Split 604 pages into 8 worker chunks
    all_pairs = [(p, base_idx + (p - 1)) for p in range(1, 605)]
    n_workers = 8
    chunk_size = (len(all_pairs) + n_workers - 1) // n_workers
    chunks = [
        (str(pdf_path), all_pairs[i : i + chunk_size])
        for i in range(0, len(all_pairs), chunk_size)
    ]

    page_bytes = {}
    body_boxes = {}
    with concurrent.futures.ProcessPoolExecutor(max_workers=n_workers) as ex:
        for res_list in ex.map(_render_worker, chunks):
            for mushaf_p, data, bbox in res_list:
                page_bytes[mushaf_p] = data
                body_boxes[str(mushaf_p)] = bbox

    meta = {
        "schema_version": "1.0.0-nahhas-full-pdf",
        "id": mushaf_id,
        "category": category,
        "total_pages": 604,
        "aspect_ratio": aspect,
        "full_pdf_page": True,
        "body_boxes": body_boxes,
    }

    tmp_zip = OUT_DIR / f"{mushaf_id}.zip.tmp"
    with zipfile.ZipFile(tmp_zip, "w", compression=zipfile.ZIP_STORED) as zf:
        zf.writestr("meta.json", json.dumps(meta, separators=(",", ":")).encode("utf-8"))
        for p in range(1, 605):
            zf.writestr(f"page{p:03d}.webp", page_bytes[p])
    tmp_zip.replace(zip_path)

    size_mb = zip_path.stat().st_size / (1024 * 1024)
    dt = time.time() - t0
    print(f"[DONE] {mushaf_id:35s} | {size_mb:5.2f} MB | {dt:4.1f}s | aspect={aspect}", flush=True)
    return {"id": mushaf_id, "category": category, "zip": str(zip_path), "size_bytes": zip_path.stat().st_size}


def main():
    cat_filter = sys.argv[1] if len(sys.argv) > 1 else "all"
    selected = [c for c in CATALOG if cat_filter == "all" or c[1] == cat_filter]
    print(f"Building {len(selected)} Mushaf packs (filter={cat_filter})...", flush=True)
    manifest = []
    t_all = time.time()
    for mid, cat, rel in selected:
        manifest.append(build_pack(mid, cat, rel))
    manifest_path = OUT_DIR / f"manifest_{cat_filter}.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    tot_mb = sum(m["size_bytes"] for m in manifest) / (1024 * 1024)
    print(f"ALL DONE ({len(manifest)} packs, {tot_mb:.1f} MB total) in {time.time()-t_all:.1f}s", flush=True)


if __name__ == "__main__":
    main()
