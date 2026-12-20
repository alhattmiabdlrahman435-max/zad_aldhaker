"""Build interactive assets & on-demand WebP pack for Section 3 (Sheikh Ali Al-Nahhas — Qaloon).

Generates:
  1. build/nahhas_packs/qaloon_pages.zip containing 604 WebP pages (quality=82,
     non-lossless) ready for Cloudflare R2 / GitHub Releases hosting.
  2. assets/quran/nahhas_qaloon_ayah_rects.json.gz (normalized multi-rect Ayah Objects
     with both Kufi and Madani ayah numbering)
  3. assets/quran/nahhas_qira2at_ten.json.gz (compressed v3 Ten Qira'at DB for Nahhas sheet)
"""
import concurrent.futures
import gzip
import io
import json
import time
import zipfile
from collections import defaultdict
from pathlib import Path

from PIL import Image

PNG_DIR = Path(r"E:\مصاحف القراءات الصغرى والكبرى\qaloon\app_flutter\moshafs\qaloon")
HAFAS_JSON_DIR = Path(r"E:\مصاحف القراءات الصغرى والكبرى\assets\assets\flutter_assets\assets\json\hafasJson")
QIRA2AT_SRC = Path(r"E:\مصاحف القراءات الصغرى والكبرى\assets\assets\flutter_assets\assets\json\qira2at.json")
DIGITAL_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_digital_pages.json.gz")

OUT_PACK_DIR = Path(r"E:\zad_aldhaker\build\nahhas_packs")
OUT_WEBP_STAGE_DIR = OUT_PACK_DIR / "qaloon_webp_lossless"
OUT_ZIP_PATH = OUT_PACK_DIR / "qaloon_pages.zip"
OUT_RECTS_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_ayah_rects.json.gz")
OUT_QIRA2AT_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qira2at_ten.json.gz")

REF_W = 625.0
REF_H = 970.0


def convert_chunk(pages: list[int]) -> tuple[int, int]:
    total_bytes = 0
    for p in pages:
        dst = OUT_WEBP_STAGE_DIR / f"page{p:03d}.webp"
        if dst.exists() and dst.stat().st_size > 1000:
            total_bytes += dst.stat().st_size
            continue
        im = Image.open(PNG_DIR / f"page{p:03d}.png").convert("RGBA")
        bg = Image.new("RGB", im.size, (255, 255, 255))
        bg.paste(im, mask=im.split()[3])
        buf = io.BytesIO()
        bg.save(buf, format="WEBP", lossless=True, method=4)
        data = buf.getvalue()
        dst.write_bytes(data)
        total_bytes += len(data)
    return len(pages), total_bytes


def build_ayah_rects():
    digital = json.loads(gzip.decompress(DIGITAL_GZ.read_bytes()).decode("utf-8"))
    # Map page -> ordered list of Madani (surah, ayah_madani) from KFGQPC QaloonData_v10
    madani_by_page = {}
    madani_by_surah = defaultdict(list)
    for pg_obj in digital["pages"]:
        pg = int(pg_obj["page"])
        seq = []
        for blk in pg_obj["blocks"]:
            s = int(blk["surah"])
            for a in blk["ayahs"]:
                seq.append((s, int(a["n"])))
                madani_by_surah[s].append(int(a["n"]))
        madani_by_page[pg] = seq

    pages_out = {}
    total_ayah_objects = 0
    total_rects = 0

    for p in range(1, 605):
        raw_items = json.loads((HAFAS_JSON_DIR / f"page{p}.json").read_text(encoding="utf-8"))
        # Group segments by (surah, ayah_kufi) preserving appearance order
        grouped = {}
        order = []
        for item in raw_items:
            s = int(item["sura_number"])
            a_kufi = int(item.get("ayah_number") or item.get("yah_number") or 0)
            if a_kufi <= 0:
                continue
            key = (s, a_kufi)
            if key not in grouped:
                grouped[key] = []
                order.append(key)
            min_x = max(0.0, min(REF_W, float(item["min_x"])))
            max_x = max(0.0, min(REF_W, float(item["max_x"])))
            min_y = max(0.0, min(REF_H, float(item["min_y"])))
            max_y = max(0.0, min(REF_H, float(item["max_y"])))
            if max_x <= min_x or max_y <= min_y:
                continue
            l = round(min_x / REF_W, 4)
            t = round(min_y / REF_H, 4)
            w = round((max_x - min_x) / REF_W, 4)
            h = round((max_y - min_y) / REF_H, 4)
            grouped[key].append([l, t, w, h])

        # Align each Kufi (surah, ayah_kufi) on this page to its Madani ayah number
        # using same-surah positional order on the page (with safe fallback to Kufi clamped to Madani max)
        madani_seq = madani_by_page.get(p, [])
        madani_by_s = defaultdict(list)
        for ms, ma in madani_seq:
            madani_by_s[ms].append(ma)

        kufi_seen_in_s = defaultdict(int)
        ayah_objs = []
        for s, a_kufi in order:
            rects = grouped[(s, a_kufi)]
            if not rects:
                continue
            idx_in_s = kufi_seen_in_s[s]
            kufi_seen_in_s[s] += 1
            m_list = madani_by_s.get(s, [])
            if idx_in_s < len(m_list):
                a_madani = m_list[idx_in_s]
            else:
                max_m = max(madani_by_surah.get(s, [a_kufi]))
                a_madani = min(a_kufi, max_m)
            # Special Fatiha rule: Kufi 1 = Basmalah (not counted in Madani), Kufi 2..7 -> Madani 1..6/7
            if s == 1:
                a_madani = 1 if a_kufi == 1 else min(a_kufi - 1 if a_kufi <= 6 else 7, 7)

            ayah_objs.append(
                {
                    "surah": s,
                    "ayah_madani": a_madani,
                    "ayah_kufi": a_kufi,
                    "rects": rects,
                }
            )
            total_ayah_objects += 1
            total_rects += len(rects)

        pages_out[str(p)] = ayah_objs

    payload = {
        "schema_version": "1.0.0-nahhas-ayah-rects",
        "ref_w": REF_W,
        "ref_h": REF_H,
        "total_pages": 604,
        "pages": pages_out,
    }
    raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(OUT_RECTS_GZ, "wb", compresslevel=9) as f:
        f.write(raw)

    print(
        f"AYAH_RECTS_BUILT: pages=604 objects={total_ayah_objects} rects={total_rects} "
        f"raw={len(raw):,}B gz={OUT_RECTS_GZ.stat().st_size:,}B"
    )
    for vp in [1, 2, 3, 50, 604]:
        objs = pages_out[str(vp)]
        print(
            f"  verify p{vp}: {len(objs)} ayahs, first={objs[0]['surah']}:{objs[0]['ayah_madani']}(k={objs[0]['ayah_kufi']}) "
            f"rects={len(objs[0]['rects'])}, last={objs[-1]['surah']}:{objs[-1]['ayah_madani']}(k={objs[-1]['ayah_kufi']})"
        )


def build_qira2at_gz():
    if not QIRA2AT_SRC.exists():
        print("QIRA2AT_SKIPPED: file not found")
        return
    raw = QIRA2AT_SRC.read_bytes()
    with gzip.open(OUT_QIRA2AT_GZ, "wb", compresslevel=9) as f:
        f.write(raw)
    print(f"QIRA2AT_GZ_BUILT: raw={len(raw):,}B gz={OUT_QIRA2AT_GZ.stat().st_size:,}B")


def build_zip_pack():
    OUT_PACK_DIR.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(OUT_ZIP_PATH, "w", compression=zipfile.ZIP_STORED) as zf:
        for p in range(1, 605):
            src = OUT_WEBP_STAGE_DIR / f"page{p:03d}.webp"
            zf.write(src, arcname=f"page{p:03d}.webp")
    print(
        f"ZIP_PACK_BUILT: path={OUT_ZIP_PATH} "
        f"size={OUT_ZIP_PATH.stat().st_size:,}B ({OUT_ZIP_PATH.stat().st_size / 1024 / 1024:.2f} MB)"
    )


def main():
    t0 = time.time()
    OUT_WEBP_STAGE_DIR.mkdir(parents=True, exist_ok=True)
    workers = 6
    chunks = [list(range(i, 605, workers)) for i in range(1, workers + 1)]
    total_pages, total_bytes = 0, 0
    with concurrent.futures.ProcessPoolExecutor(max_workers=workers) as ex:
        for cnt, b in ex.map(convert_chunk, chunks):
            total_pages += cnt
            total_bytes += b
    print(
        f"WEBP_LOSSLESS_DONE: pages={total_pages} total={total_bytes / 1024 / 1024:.2f} MB "
        f"elapsed={time.time() - t0:.1f}s"
    )
    build_zip_pack()
    build_ayah_rects()
    build_qira2at_gz()


if __name__ == "__main__":
    main()
