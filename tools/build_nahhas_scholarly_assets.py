"""Build compact, clean, Section-3-only scholarly assets from com.khair.zad JSONs:
- assets/quran/nahhas_scholarly/nahhas_e3rab.json.gz       ("s:a" -> clean I'rab text)
- assets/quran/nahhas_scholarly/nahhas_moyasar.json.gz     ("s:a" -> clean Tafsir text)
- assets/quran/nahhas_scholarly/nahhas_words_meaning.json.gz ("s:a" -> [[word, meaning], ...])
"""
import gzip
import html
import json
import re
from pathlib import Path

SRC = Path(r"E:\مصاحف القراءات الصغرى والكبرى\assets\assets\flutter_assets\assets\json")
OUT = Path(r"E:\zad_aldhaker\assets\quran\nahhas_scholarly")
OUT.mkdir(parents=True, exist_ok=True)

_TAG_RE = re.compile(r"<[^>]+>")
_BR_RE = re.compile(r"</p>\s*<p>|<br\s*/?>", re.I)


def clean_html(raw: str) -> str:
    if not raw:
        return ""
    s = _BR_RE.sub("\n", raw)
    s = _TAG_RE.sub("", s)
    s = html.unescape(s)
    lines = [" ".join(line.split()) for line in s.splitlines()]
    return "\n".join(l for l in lines if l)


def write_gz(name: str, obj):
    raw = json.dumps(obj, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    dst = OUT / name
    dst.write_bytes(gzip.compress(raw, compresslevel=9))
    print(f"Wrote {dst.name:30s} entries={len(obj):5d}  size={dst.stat().st_size/1024:.1f} KB")


def main():
    # 1. e3rab.json
    e3 = json.loads((SRC / "e3rab.json").read_text(encoding="utf-8"))
    e3_map = {}
    for sura in e3["quran"]["sura"]:
        s = int(sura["-index"])
        ayas = sura["aya"]
        if isinstance(ayas, dict):
            ayas = [ayas]
        for aya in ayas:
            a = int(aya["-index"])
            txt = clean_html(aya.get("e3rab", ""))
            if txt:
                e3_map[f"{s}:{a}"] = txt
    write_gz("nahhas_e3rab.json.gz", e3_map)

    # 2. moyasarTafseer.json
    my = json.loads((SRC / "moyasarTafseer.json").read_text(encoding="utf-8"))
    my_map = {}
    surahs = my.get("data", {}).get("surahs", [])
    for sura in surahs:
        s = int(sura["number"])
        for aya in sura.get("ayahs", []):
            a = int(aya["numberInSurah"])
            txt = clean_html(aya.get("text", ""))
            if txt:
                my_map[f"{s}:{a}"] = txt
    write_gz("nahhas_moyasar.json.gz", my_map)

    # 3. WordsMeaning.json
    wm = json.loads((SRC / "WordsMeaning.json").read_text(encoding="utf-8"))
    wm_map = {}
    for item in wm:
        s = int(item.get("SoraNo", 0))
        a = int(item.get("FromAyah", 0))
        w = (item.get("Word") or item.get("OrigWord") or "").strip()
        m = (item.get("WordMeaning") or "").strip()
        if s > 0 and a > 0 and w and m:
            wm_map.setdefault(f"{s}:{a}", []).append([w, m])
    write_gz("nahhas_words_meaning.json.gz", wm_map)


if __name__ == "__main__":
    main()
