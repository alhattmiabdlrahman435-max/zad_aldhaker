"""Task 30: Build compact 604-page digital Qaloon Mushaf asset (gzipped JSON)
from KFGQPC QaloonData_v10.json + Task 26 qaloon_full_structured.json.

Output: assets/quran/nahhas_qaloon_digital_pages.json.gz
"""
import gzip
import json
import re
from collections import defaultdict
from pathlib import Path

QALOON_REF = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery\tools\ref\QaloonData_v10.json")
STRUCTURED = Path(r"E:\zad_aldhaker\tools\ali_alnahhas_pilot\output\qaloon_full_structured.json")
OUT_GZ = Path(r"E:\zad_aldhaker\assets\quran\nahhas_qaloon_digital_pages.json.gz")


def main():
    ref_rows = json.loads(QALOON_REF.read_text(encoding="utf-8"))
    structured = json.loads(STRUCTURED.read_text(encoding="utf-8"))

    surah_names = {s["number"]: s["name"] for s in structured["surahs"]}
    surah_counts = {s["number"]: s["ayah_count"] for s in structured["surahs"]}

    # Map (surah, ayah) -> note IDs, and unplaced notes -> printed page
    notes_by_ayah = defaultdict(list)
    footnotes_by_page = defaultdict(list)
    for n in structured["notes"]:
        if n.get("surah") and n.get("ayah") and n.get("verification_status") != "GENERAL_NOTE":
            notes_by_ayah[(n["surah"], n["ayah"])].append(n["id"])
        else:
            pg = n.get("page")
            if pg:
                footnotes_by_page[int(pg)].append(n["id"])

    pages_dict = {}
    surah_first_page = {}
    surah_ayah_pages = defaultdict(dict)

    for r in ref_rows:
        pg = int(str(r["page"]).split("-")[0])
        sno = int(r["sura_no"])
        ano = int(r["aya_no"])
        jozz = int(r["jozz"])
        txt = re.sub(r"\s*[\d٠-٩]+$", "", r["aya_text"]).strip()

        surah_first_page.setdefault(sno, pg)
        surah_ayah_pages[sno][ano] = pg

        page_obj = pages_dict.setdefault(pg, {"page": pg, "jozz": jozz, "blocks": []})
        if not page_obj["blocks"] or page_obj["blocks"][-1]["surah"] != sno:
            page_obj["blocks"].append(
                {
                    "surah": sno,
                    "name": surah_names.get(sno, r["sura_name_ar"]),
                    "is_start": ano == 1,
                    "ayahs": [],
                }
            )

        ayah_obj = {"n": ano, "t": txt}
        nids = notes_by_ayah.get((sno, ano))
        if nids:
            ayah_obj["note_ids"] = nids
        page_obj["blocks"][-1]["ayahs"].append(ayah_obj)

    pages_list = []
    for pg in sorted(pages_dict.keys()):
        p = pages_dict[pg]
        fns = footnotes_by_page.get(pg)
        if fns:
            p["footnote_ids"] = fns
        pages_list.append(p)

    surah_index = [
        {
            "n": sno,
            "name": surah_names[sno],
            "ayah_count": surah_counts[sno],
            "page": surah_first_page[sno],
            "ayah_pages": {str(k): v for k, v in sorted(surah_ayah_pages[sno].items())},
        }
        for sno in sorted(surah_names.keys())
    ]

    payload = {
        "schema_version": "3.0.0-digital-interactive",
        "title": "مصحف قالون من الشاطبية والطيبة",
        "riwaya": "قالون عن نافع",
        "total_pages": len(pages_list),
        "surahs": surah_index,
        "pages": pages_list,
    }
    raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(OUT_GZ, "wb", compresslevel=9) as f:
        f.write(raw)
    print(
        f"DIGITAL_PAGES_BUILT: pages={len(pages_list)} surahs={len(surah_index)} "
        f"ayahs={len(ref_rows)} raw={len(raw):,}B gz={OUT_GZ.stat().st_size:,}B"
    )


if __name__ == "__main__":
    main()
