"""Builds assets/names/asma_husna.json.gz from rn0x/Names_Of_Allah_Json (MIT).

Source book: «شرح أسماء الله الحسنى في ضوء الكتاب والسنة» — سعيد بن علي بن وهف القحطاني.
The upstream `explanation` field is capped at 2000 chars, so a truncated tail is trimmed back
to the last complete sentence and flagged (`t: 1`) instead of ending mid-word.
"""
import gzip
import json
import re
import sys
from pathlib import Path

SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("build/duas_src/names.json")
OUT = Path("assets/names/asma_husna.json.gz")

AR_DIGITS = "٠١٢٣٤٥٦٧٨٩"
DIACRITICS = set("\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652\u0653\u0654\u0655\u0670\u0640")


def strip_heading(s: str, plain_by_id: dict) -> str:
    """Removes the glued numbered heading: '٩٩ - الشَّافِيالشفاء ...' -> 'الشفاء ...'."""
    pos = 0
    while True:
        m = re.match(rf"\s*([{AR_DIGITS}]+)\s*-\s*", s[pos:])
        if not m:
            break
        num = int("".join(str(AR_DIGITS.index(c)) for c in m.group(1)))
        plain = plain_by_id.get(num)
        if not plain:
            break
        pos += m.end()
        want = len(plain.replace(" ", ""))
        seen = 0
        while pos < len(s) and seen < want:
            ch = s[pos]
            if ch == " ":
                pos += 1
                continue
            if ch not in DIACRITICS:
                seen += 1
            pos += 1
        while pos < len(s) and s[pos] in DIACRITICS:
            pos += 1
        sep = re.match(r"\s*[،,]\s*", s[pos:])
        if sep:
            pos += sep.end()
    return s[pos:].lstrip()


def clean_explanation(text: str, plain_by_id: dict):
    s = strip_heading(text.strip(), plain_by_id)
    truncated = False
    if len(text) >= 1990:
        end = max(s.rfind("."), s.rfind("؛"), s.rfind("\n"))
        if end > len(s) * 0.25:
            s = s[: end + 1].strip()
        else:
            comma = s.rfind("،")
            s = (s[:comma] if comma > 0 else s).strip()
        truncated = True
        s = s.rstrip("\u060c, ")
    return s, truncated


def main():
    data = json.loads(SRC.read_text(encoding="utf-8"))
    names = []
    plain_by_id = {x["id"]: x["name"].strip() for x in data}
    for x in data:
        expl, trunc = clean_explanation(x.get("explanation") or "", plain_by_id)
        item = {
            "i": x["id"],
            "n": x["name_arabic"].strip(),
            "p": x["name"].strip(),  # plain (no diacritics) for search
            "m": (x.get("meaning") or "").strip(),
            "e": expl,
            "q": [
                {"t": (q.get("text") or "").replace("\n", " ").strip(), "s": (q.get("source") or "").strip()}
                for q in (x.get("quran_evidence") or [])
                if (q.get("text") or "").strip()
            ],
            "h": [
                {"t": (h.get("text") or "").replace("\n", " ").strip(), "s": (h.get("source") or "") or ""}
                for h in (x.get("hadith_evidence") or [])
                if (h.get("text") or "").strip()
            ],
            "pg": (x.get("book_reference") or {}).get("page"),
        }
        if trunc:
            item["t"] = 1
        names.append(item)

    payload = {
        "source": "شرح أسماء الله الحسنى في ضوء الكتاب والسنة — سعيد بن علي بن وهف القحطاني",
        "dataset": "github.com/rn0x/Names_Of_Allah_Json (MIT)",
        "names": names,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(OUT, "wb", compresslevel=9) as f:
        f.write(raw)
    print(f"names={len(names)} raw={len(raw)/1024:.0f}KB gz={OUT.stat().st_size/1024:.0f}KB "
          f"truncated={sum(1 for n in names if n.get('t'))}")


if __name__ == "__main__":
    main()
