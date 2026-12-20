"""Compress all 22 extracted 15-line Mushaf folders (page001.png..page604.png)
into crisp quantized lossless WebP ZIP packs ready for GitHub Releases (`moshafs-v1.0`).
"""
import concurrent.futures
import io
import time
import zipfile
from pathlib import Path

from PIL import Image

SRC_ROOT = Path(r"E:\zad_aldhaker\build\extracted_moshafs\app_flutter\moshafs")
OUT_DIR = Path(r"E:\zad_aldhaker\build\nahhas_packs\moshafs")
OUT_DIR.mkdir(parents=True, exist_ok=True)


def _encode_chunk(args: tuple[str, list[int]]) -> list[tuple[int, bytes]]:
    folder_str, pages = args
    folder = Path(folder_str)
    out = []
    for p in pages:
        im = Image.open(folder / f"page{p:03d}.png").convert("RGBA")
        bg = Image.new("RGB", im.size, (255, 255, 255))
        bg.paste(im, mask=im.split()[3])
        colors = 128 if p <= 2 else 32
        q = bg.quantize(colors=colors, method=Image.Quantize.FASTOCTREE).convert("RGB")
        buf = io.BytesIO()
        q.save(buf, format="WEBP", lossless=True, method=4)
        out.append((p, buf.getvalue()))
    return out


def build_one(folder: Path) -> None:
    name = folder.name
    zip_path = OUT_DIR / f"{name}.zip"
    if zip_path.exists() and zip_path.stat().st_size > 1_000_000:
        try:
            with zipfile.ZipFile(zip_path, "r") as zf:
                if "page001.webp" in zf.namelist() and "page604.webp" in zf.namelist():
                    print(f"[SKIP] {name:28s} ({zip_path.stat().st_size/1048576:.1f} MB)", flush=True)
                    return
        except Exception:
            pass

    t0 = time.time()
    all_pages = list(range(1, 605))
    n_workers = 8
    chunk_sz = (len(all_pages) + n_workers - 1) // n_workers
    chunks = [(str(folder), all_pages[i : i + chunk_sz]) for i in range(0, len(all_pages), chunk_sz)]

    page_map = {}
    with concurrent.futures.ProcessPoolExecutor(max_workers=n_workers) as ex:
        for res in ex.map(_encode_chunk, chunks):
            for p, data in res:
                page_map[p] = data

    tmp = OUT_DIR / f"{name}.zip.tmp"
    with zipfile.ZipFile(tmp, "w", compression=zipfile.ZIP_STORED) as zf:
        for p in range(1, 605):
            zf.writestr(f"page{p:03d}.webp", page_map[p])
    tmp.replace(zip_path)
    mb = zip_path.stat().st_size / (1024 * 1024)
    print(f"[DONE] {name:28s} | {mb:5.1f} MB | {time.time()-t0:4.1f}s", flush=True)


def main():
    t0 = time.time()
    folders = [d for d in sorted(SRC_ROOT.iterdir()) if d.is_dir() and d.name != "qaloon"]
    print(f"Compressing {len(folders)} extracted Mushafs to WebP lossless...", flush=True)
    for f in folders:
        build_one(f)
    tot = sum((OUT_DIR / f"{f.name}.zip").stat().st_size for f in folders) / (1024 * 1024)
    print(f"ALL {len(folders)} PACKS READY ({tot:.1f} MB total) in {time.time()-t0:.1f}s", flush=True)


if __name__ == "__main__":
    main()
