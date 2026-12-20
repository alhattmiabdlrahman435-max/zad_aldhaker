"""Task 28 Stage 1: Audit Qaloon PDF, page mapping, coordinates & WebP vs SVG benchmark."""
import io
import json
import time
from pathlib import Path
import pymupdf
from PIL import Image

pdf_path = Path(r"E:\مصاحف القراءات الصغرى والكبرى\1.مصحف قالون من الشاطبية والطيبة.pdf")
m1_path = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery\tools\work\m1_extracted.json")
ref_path = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery\tools\ref\QaloonData_v10.json")

doc = pymupdf.open(pdf_path)
m1 = json.loads(m1_path.read_text(encoding="utf-8"))
ref = json.loads(ref_path.read_text(encoding="utf-8"))

print(f"PDF_TOTAL_PAGES={len(doc)} PDF_SIZE_BYTES={pdf_path.stat().st_size:,}")
print(f"M1_PAGES={len(m1['pages'])} REF_AYAHS={len(ref)} REF_KEYS={list(ref[0].keys())}")

offsets = {}
for p in m1["pages"]:
    pp = p.get("printed_page")
    if pp is not None:
        d = p["pdf_page"] - pp
        offsets[d] = offsets.get(d, 0) + 1
print("PDF_TO_PRINTED_OFFSETS:", offsets)

for idx in [0, 1, 2, 3, 4, 51, 300, 603, 604]:
    p = m1["pages"][idx]
    print(
        f"  pdf={p['pdf_page']} printed={p['printed_page']} size={p['size']} "
        f"notes={len(p['notes'])} foot={len(p['footnotes'])} hl={len(p['highlights'])} "
        f"surah_starts={p['surah_starts']}"
    )

# Find sample footnote pages & multi-color pages
foot_pages = [p["pdf_page"] for p in m1["pages"] if p["footnotes"]]
multi_color_pages = [
    p["pdf_page"]
    for p in m1["pages"]
    if len({h["category"] for h in p["highlights"]}) >= 3
]
print(f"FOOTNOTE_PAGES_COUNT={len(foot_pages)} FIRST_5={foot_pages[:5]}")
print(f"MULTI_COLOR_3PLUS_COUNT={len(multi_color_pages)} FIRST_5={multi_color_pages[:5]}")

# Benchmark WebP (180 & 200 DPI) vs SVG on 5 representative pages
bench_pages = [0, 2, 51, 300, 604]
for dpi, q in [(160, 80), (180, 82), (200, 82)]:
    sizes = []
    t0 = time.time()
    for bp in bench_pages:
        pix = doc[bp].get_pixmap(dpi=dpi, alpha=False)
        img = Image.frombytes("RGB", [pix.width, pix.height], pix.samples)
        buf = io.BytesIO()
        img.save(buf, format="WEBP", quality=q, method=4)
        sizes.append(len(buf.getvalue()))
    dt = (time.time() - t0) / len(bench_pages) * 1000
    avg_kb = sum(sizes) / len(sizes) / 1024
    est_mb = avg_kb * len(doc) / 1024
    print(f"WEBP dpi={dpi} q={q} ({pix.width}x{pix.height}): avg={avg_kb:.1f}KB, est_605={est_mb:.1f}MB, render={dt:.0f}ms/page")

svg_sizes = []
for bp in bench_pages:
    svg_txt = doc[bp].get_svg_image(text_as_path=True)
    svg_sizes.append(len(svg_txt.encode("utf-8")))
print(f"SVG (text_as_path): avg={sum(svg_sizes)/len(svg_sizes)/1024:.1f}KB, est_605={sum(svg_sizes)/len(svg_sizes)*len(doc)/1024/1024:.1f}MB")
