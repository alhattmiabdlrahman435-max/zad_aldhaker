import json
import statistics
from pathlib import Path
from PIL import Image, ImageDraw

MOSHAFS_DIR = Path(r"E:\zad_aldhaker\build\extracted_moshafs\app_flutter\moshafs")
HAFAS_JSON_DIR = Path(r"E:\مصاحف القراءات الصغرى والكبرى\assets\assets\flutter_assets\assets\json\hafasJson")
OUT_ASSET = Path(r"E:\zad_aldhaker\assets\quran\nahhas_moshaf_layouts.json")
DEBUG_DIR = Path(r"C:\Users\ASUS\.gemini\antigravity\brain\12922ee0-791f-4678-932e-3cc9b014533d\scratch\audit_moshafs\verify_overlays")
DEBUG_DIR.mkdir(parents=True, exist_ok=True)

BODY_ONLY = {
    "asbahani", "dory", "hafas", "hafasQasr", "ibngmaz", "ibnZakwan",
    "qaloon", "qaloonEskan", "qaloonTwasotWEskan", "qaloonTwasotWSela",
    "qonbol", "rouh", "shooba", "sosy", "warsh", "warshFathWQasrBadl",
}

ODD_PAGES = [3, 21, 51, 101, 201]
EVEN_PAGES = [4, 20, 50, 100, 200]


def group_runs(indices, gap=3):
    if not indices:
        return []
    runs = []
    cur = [indices[0]]
    for c in indices[1:]:
        if c - cur[-1] <= gap:
            cur.append(c)
        else:
            runs.append(cur)
            cur = [c]
    runs.append(cur)
    return runs


def detect_inner_frame_on_page(img_path: Path):
    """
    Exact inner 15-line text frame detector on a 400px-wide grayscale thumbnail.
    Handles both odd (margin on right) and even (margin on left) pages, as well
    as Mushafs with top mosque-dome headers (twasot, ashra, sab3a, thlatha).
    """
    im_orig = Image.open(img_path)
    orig_w, orig_h = im_orig.size
    w = 400
    h = max(1, int(round(orig_h * (w / orig_w))))
    im = im_orig.convert("RGBA").convert("L").resize((w, h), Image.Resampling.BILINEAR)
    raw = im.tobytes()

    # 1. Vertical projection over middle 55% height (purely inside the 15-line frame)
    y_lo, y_hi = int(h * 0.16), int(h * 0.70)
    span_y = max(1, y_hi - y_lo)
    col_cov = [0.0] * w
    for y in range(y_lo, y_hi):
        row_off = y * w
        for x in range(w):
            if raw[row_off + x] < 235:
                col_cov[x] += 1.0
    col_cov = [c / span_y for c in col_cov]

    # Find vertical border columns (continuous > 0.65 ink over 55% height)
    # Search left half [0 .. 0.45*w] and right half [0.55*w .. w]
    def find_v_borders(thresh):
        lc = [x for x in range(0, int(w * 0.45)) if col_cov[x] > thresh]
        rc = [x for x in range(int(w * 0.55), w) if col_cov[x] > thresh]
        return lc, rc

    left_cols, right_cols = find_v_borders(0.65)
    if not left_cols or not right_cols:
        left_cols, right_cols = find_v_borders(0.50)
    if not left_cols or not right_cols:
        left_cols, right_cols = find_v_borders(0.38)
    if not left_cols or not right_cols:
        return None

    # Inner edge of left ornate border: rightmost run in left_cols that is close to text
    # Wait: sometimes there's an outer margin border at x=0.01 and inner body border at x=0.25 (on even pages!)
    # So pick the INNERMOST strong vertical border (rightmost run on left half, leftmost run on right half)
    l_runs = group_runs(left_cols, gap=4)
    r_runs = group_runs(right_cols, gap=4)

    # Pick pair (lr, rr) whose width matches 0.52*w .. 0.85*w (standard 15-line body width)
    best_pair = None
    best_score = -1.0
    for lr in l_runs:
        for rr in r_runs:
            xl = lr[-1]
            xr = rr[0]
            bw_frac = (xr - xl) / w
            if 0.50 <= bw_frac <= 0.86:
                # Prefer stronger border runs
                score = min(len(lr), 20) + min(len(rr), 20) + (1.0 - abs(bw_frac - 0.68)) * 10
                if score > best_score:
                    best_score = score
                    best_pair = (xl, xr)

    if best_pair is None:
        xl = l_runs[-1][-1]
        xr = r_runs[0][0]
    else:
        xl, xr = best_pair

    if xr <= xl + w * 0.42:
        return None

    # 2. Horizontal projection strictly inside [xl+4 .. xr-4]
    ixl = min(xr - 1, xl + 3)
    ixr = max(ixl + 1, xr - 3)
    span_x = max(1, ixr - ixl)
    row_cov = [0.0] * h
    for y in range(h):
        row_off = y * w
        cnt = 0
        for x in range(ixl, ixr):
            if raw[row_off + x] < 235:
                cnt += 1
        row_cov[y] = cnt / span_x

    # Top inner border: LOWEST continuous horizontal border line (> 0.60 coverage) in y in [0.01*h .. 0.14*h]
    # Why lowest? Because mosque domes / surah header bar sit ABOVE the inner top line!
    top_rows = [y for y in range(int(h * 0.01), int(h * 0.145)) if row_cov[y] > 0.60]
    if not top_rows:
        top_rows = [y for y in range(int(h * 0.01), int(h * 0.145)) if row_cov[y] > 0.45]

    # Bottom inner border: HIGHEST continuous horizontal border line (> 0.60 coverage) in y in [0.64*h .. 0.96*h]
    # Why highest? Because Usool footer / page number sit BELOW the inner bottom line!
    bot_rows = [y for y in range(int(h * 0.64), int(h * 0.96)) if row_cov[y] > 0.60]
    if not bot_rows:
        bot_rows = [y for y in range(int(h * 0.64), int(h * 0.96)) if row_cov[y] > 0.45]

    if not top_rows or not bot_rows:
        return None

    t_runs = group_runs(top_rows, gap=3)
    b_runs = group_runs(bot_rows, gap=3)

    # Pick the pair (tr, br) whose resulting aspect ratio (bw*orig_w)/(bh*orig_h) is closest to 0.635!
    best_v = None
    best_err = 999.0
    bw_px = (xr - xl) / w * orig_w
    for tr in t_runs:
        for br in b_runs:
            yt = tr[-1]
            yb = br[0]
            if yb <= yt + h * 0.50:
                continue
            bh_px = (yb - yt) / h * orig_h
            aspect = bw_px / bh_px
            err = abs(aspect - 0.635)
            if err < best_err:
                best_err = err
                best_v = (yt, yb)

    if best_v is None:
        return None

    yt, yb = best_v
    return (xl / w, yt / h, (xr - xl) / w, (yb - yt) / h)


def median_box(folder: Path, pages):
    samples = []
    for pg in pages:
        fp = folder / f"page{pg:03d}.png"
        if fp.exists():
            res = detect_inner_frame_on_page(fp)
            if res is not None:
                samples.append(res)
    if not samples:
        return None, 0
    return [
        round(statistics.median(s[0] for s in samples), 4),
        round(statistics.median(s[1] for s in samples), 4),
        round(statistics.median(s[2] for s in samples), 4),
        round(statistics.median(s[3] for s in samples), 4),
    ], len(samples)


def main():
    layouts = {}
    for folder in sorted(MOSHAFS_DIR.iterdir()):
        if not folder.is_dir():
            continue
        name = folder.name
        p3 = folder / "page003.png"
        if not p3.exists():
            continue
        im = Image.open(p3)
        w, h = im.size
        ratio = round(w / h, 4)

        if name in BODY_ONLY:
            layouts[name] = {
                "type": "body_only",
                "ratio": ratio,
                "box_odd": [0.0, 0.0, 1.0, 1.0],
                "box_even": [0.0, 0.0, 1.0, 1.0],
            }
            continue

        odd_box, n_odd = median_box(folder, ODD_PAGES)
        even_box, n_even = median_box(folder, EVEN_PAGES)
        if odd_box is None and even_box is not None:
            odd_box = even_box
        if even_box is None and odd_box is not None:
            even_box = odd_box
        if odd_box is None:
            odd_box = [0.05, 0.05, 0.72, 0.80]
            even_box = [0.23, 0.05, 0.72, 0.80]

        asp_o = round((odd_box[2] * w) / (odd_box[3] * h), 3)
        asp_e = round((even_box[2] * w) / (even_box[3] * h), 3)
        print(f"{name:28s} odd={odd_box} ({asp_o}, n={n_odd}) | even={even_box} ({asp_e}, n={n_even})")
        layouts[name] = {
            "type": "with_margin",
            "ratio": ratio,
            "box_odd": odd_box,
            "box_even": even_box,
        }

    if "qaloon" in layouts:
        layouts["qaloon_pages"] = layouts["qaloon"]

    OUT_ASSET.parent.mkdir(parents=True, exist_ok=True)
    OUT_ASSET.write_text(json.dumps(layouts, indent=2, sort_keys=True), encoding="utf-8")
    print(f"\nSaved {len(layouts)} layouts -> {OUT_ASSET}")

    # Render visual verification overlays for odd (p3) AND even (p4) pages
    for sample_name, pg in [("twasot", 3), ("twasot", 4), ("kesa2iAndDory", 4), ("ashra", 3), ("beziWqonbol", 3)]:
        fp = MOSHAFS_DIR / sample_name / f"page{pg:03d}.png"
        hj = HAFAS_JSON_DIR / f"page{pg}.json"
        if not fp.exists() or not hj.exists():
            continue
        im = Image.open(fp).convert("RGBA")
        w, h = im.size
        overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        draw = ImageDraw.Draw(overlay)
        box_key = "box_odd" if pg % 2 == 1 else "box_even"
        bl, bt, bw, bh = layouts[sample_name][box_key]
        draw.rectangle(
            [bl * w, bt * h, (bl + bw) * w, (bt + bh) * h],
            outline=(0, 120, 255, 220),
            width=4,
        )
        items = json.loads(hj.read_text(encoding="utf-8"))
        # Highlight 2 distinct ayahs on the page
        seen_ayahs = []
        for it in items:
            a = it.get("ayah_number", it.get("yah_number"))
            if a not in seen_ayahs:
                seen_ayahs.append(a)
        pick = set(seen_ayahs[2:4]) if len(seen_ayahs) >= 4 else set(seen_ayahs[:2])
        for it in items:
            a = it.get("ayah_number", it.get("yah_number"))
            if a not in pick:
                continue
            color = (255, 200, 0, 95) if a == sorted(pick)[0] else (0, 200, 90, 95)
            x1 = bl * w + (it["min_x"] / 625.0) * (bw * w)
            x2 = bl * w + (it["max_x"] / 625.0) * (bw * w)
            y1 = bt * h + (it["min_y"] / 970.0) * (bh * h)
            y2 = bt * h + (it["max_y"] / 970.0) * (bh * h)
            draw.rectangle([x1, y1, x2, y2], fill=color)
        merged = Image.alpha_composite(im, overlay).convert("RGB")
        merged.save(DEBUG_DIR / f"verify_{sample_name}_p{pg}.png")
    print(f"Saved verification overlays -> {DEBUG_DIR}")


if __name__ == "__main__":
    main()
