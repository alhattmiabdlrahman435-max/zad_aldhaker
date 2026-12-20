"""Task 29 Stage 1: Deep audit of ayah_markers in m1_extracted.json."""
import json
import sys
from collections import Counter
from pathlib import Path

QALOON_TOOLS = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery\tools")
M1_PATH = QALOON_TOOLS / "work/m1_extracted.json"

sys.path.insert(0, str(QALOON_TOOLS))
from build_text_json import KUFI, reading_order

m1 = json.loads(M1_PATH.read_text(encoding="utf-8"))

raw_total = 0
valid_bbox = 0
out_of_bounds = 0
bbox_widths = []
bbox_heights = []

# Walk pages 3..605 in reading order assigning exact Kufi (surah, ayah)
s = 1
last = 0
assigned = []
issues = []
seen = Counter()

for p in m1["pages"]:
    pdf_page = p["pdf_page"]
    w, h = float(p["size"][0]), float(p["size"][1])
    markers = p.get("ayah_markers", [])
    raw_total += len(markers)
    if pdf_page <= 2:
        continue
    for m in reading_order(markers):
        bb = m.get("bbox")
        if not bb or len(bb) != 4:
            continue
        x0, y0, x1, y1 = [float(v) for v in bb]
        if 0 <= x0 < x1 <= w + 2 and 0 <= y0 < y1 <= h + 2:
            valid_bbox += 1
            bbox_widths.append(x1 - x0)
            bbox_heights.append(y1 - y0)
        else:
            out_of_bounds += 1
            continue

        a = m.get("ayah")
        if a is None:
            continue
        if a == last + 1:
            pass
        elif a == 1 and last == KUFI[s - 1] and s < 114:
            s += 1
        elif s < 114 and a == 1 and last >= KUFI[s - 1] - 1:
            issues.append(f"p{pdf_page}: missed last ayah of surah {s} (last={last}/{KUFI[s-1]})")
            s += 1
        else:
            issues.append(f"p{pdf_page}: unexpected {s}:{last} -> {a}")
            if a <= last:
                continue
        last = a
        seen[(s, a)] += 1
        assigned.append((pdf_page, s, a, bb))

expected_kufi = set()
for s_idx, cnt in enumerate(KUFI, start=1):
    for a_num in range(1, cnt + 1):
        expected_kufi.add((s_idx, a_num))

found_set = set(seen.keys())
missing = sorted(expected_kufi - found_set)
duplicates = [(k, v) for k, v in seen.items() if v > 1]

# Check overlap with margin column (x >= 0.68 * W) or footnotes (y >= 0.79 * H)
margin_overlaps = 0
for pdf_page, s_num, a_num, bb in assigned:
    x0, y0, x1, y1 = bb
    if x1 > 484.8 * 0.68:
        margin_overlaps += 1

print(json.dumps({
    "raw_total_markers": raw_total,
    "valid_bbox_in_body": valid_bbox,
    "out_of_bounds": out_of_bounds,
    "assigned_unique_ayahs": len(found_set),
    "expected_kufi_total": len(expected_kufi),
    "coverage_pct": round(100 * len(found_set) / len(expected_kufi), 2),
    "missing_count": len(missing),
    "missing_sample": missing[:15],
    "duplicates_count": len(duplicates),
    "sequence_issues_count": len(issues),
    "sequence_issues_sample": issues[:10],
    "avg_bbox_w_pt": round(sum(bbox_widths) / len(bbox_widths), 1),
    "avg_bbox_h_pt": round(sum(bbox_heights) / len(bbox_heights), 1),
    "margin_column_overlaps": margin_overlaps,
}, ensure_ascii=False, indent=2))
