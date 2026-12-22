"""Compresses the remaining 4 Section 3 tafsirs/translations into flat
{"surah:ayah": "text"} gzipped JSON assets under assets/quran/nahhas_scholarly/.
"""
import gzip
import json
import re
from pathlib import Path

SRC_DIR = Path(r"E:\مصاحف القراءات الصغرى والكبرى\assets\assets\flutter_assets\assets\json")
OUT_DIR = Path("assets/quran/nahhas_scholarly")


def clean_text(s: str) -> str:
    if not s:
        return ""
    s = s.replace("\r\n", "\n").replace("\r", "\n")
    s = re.sub(r"[ \t]+", " ", s)
    s = re.sub(r"\n{3,}", "\n\n", s)
    return s.strip()


def write_gz(out_name: str, mapping: dict) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_DIR / out_name
    raw = json.dumps(mapping, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(out_path, "wb", compresslevel=9) as f:
        f.write(raw)
    print(f"{out_name}: entries={len(mapping)} raw={len(raw)/1024/1024:.2f}MB gz={out_path.stat().st_size/1024/1024:.2f}MB")


def build_quran_sura_map(src_name: str, field_candidates: tuple[str, ...]) -> dict:
    data = json.loads((SRC_DIR / src_name).read_text(encoding="utf-8-sig"))
    suras = data["quran"]["sura"]
    out = {}
    for s in suras:
        s_idx = int(s["-index"])
        ayas = s["aya"]
        if isinstance(ayas, dict):
            ayas = [ayas]
        for a in ayas:
            a_idx = int(a["-index"])
            val = ""
            for fc in field_candidates:
                if a.get(fc):
                    val = clean_text(str(a[fc]))
                    if val:
                        break
            if val:
                out[f"{s_idx}:{a_idx}"] = val
    return out


def build_english() -> dict:
    data = json.loads((SRC_DIR / "englishTranslation.json").read_text(encoding="utf-8-sig"))
    out = {}
    for item in data:
        s = int(item["sura"])
        a = int(item["aya"])
        txt = clean_text(str(item.get("text") or ""))
        if txt:
            out[f"{s}:{a}"] = txt
    return out


def main():
    # Jalalayn stores tafsir text inside "-text" (same format as Mushaf-with-tafsir XML->JSON)
    jalalayn = build_quran_sura_map("ar.jalalayn.json", ("tafsir", "-text"))
    kather = build_quran_sura_map("kather.json", ("tafsir",))
    tabary = build_quran_sura_map("tabary.json", ("tafsir",))
    english = build_english()

    write_gz("nahhas_jalalayn.json.gz", jalalayn)
    write_gz("nahhas_kather.json.gz", kather)
    write_gz("nahhas_tabary.json.gz", tabary)
    write_gz("nahhas_english.json.gz", english)

    # Sanity check sample 1:2 & 2:255
    for label, m in (("jalalayn", jalalayn), ("kather", kather), ("tabary", tabary), ("english", english)):
        sample = m.get("2:255", "")[:80].replace("\n", " ")
        print(f"  sample {label} 2:255: {sample}...")


if __name__ == "__main__":
    main()
