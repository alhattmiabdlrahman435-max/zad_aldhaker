#!/usr/bin/env python3
"""Build assets/quran/nahhas_books/nahhas_mutoon.json.gz containing 5 canonical
classical mutoon (100% offline):
  - حرز الأماني ووجه التهاني (الشاطبية) — QZTA/qiraat-api
  - الدرة المضية في القراءات الثلاث المتممة للعشر — AuthenticIlm/Shamela4_Full_DB (MIT)
  - طيبة النشر في القراءات العشر — AuthenticIlm/Shamela4_Full_DB (MIT)
  - المقدمة الجزرية — QZTA/qiraat-api
  - تحفة الأطفال والغلمان — QZTA/qiraat-api
"""

from __future__ import annotations

import gzip
import html
import json
import pathlib
import re
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "quran" / "nahhas_books"
OUT_FILE = OUT_DIR / "nahhas_mutoon.json.gz"

QZTA_BASE = "https://raw.githubusercontent.com/QZTA/qiraat-api/main/data"
HF_BASE = "https://huggingface.co/datasets/AuthenticIlm/Shamela4_Full_DB/raw/main"

ARABIC_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")
VERSE_RE = re.compile(r"^([0-9٠-٩]+)\s*[-–.]\s*(.+)$")
MARKER_RE = re.compile(r"^\([0-9٠-٩]+/[0-9٠-٩]+\)$")
STARS_RE = re.compile(r"^[\*\s۞\-_=•]+$")
TITLE_TAG_RE = re.compile(r"<span[^>]*data-type=[\"']title[\"'][^>]*>(.*?)</span>", re.S)
HTML_TAG_RE = re.compile(r"<[^>]+>")


def fetch_text(url: str) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": "zad-aldhaker-mutoon-builder"})
    with urllib.request.urlopen(req, timeout=45) as resp:
        return resp.read().decode("utf-8-sig")


def _clean_heading(raw: str) -> str:
    s = HTML_TAG_RE.sub(" ", raw)
    s = html.unescape(s)
    s = re.sub(r"\s*[0-9٠-٩]+\s*$", "", s).strip()
    s = re.sub(r"\s*\([0-9٠-٩]+\)\s*$", "", s).strip()
    s = re.sub(r"\s+", " ", s)
    return s.strip("*•۞ ()")


def parse_qzta_matn(text: str, matn_id: str) -> tuple[list[dict], list[dict]]:
    verses: list[dict] = []
    chapters: list[dict] = [{"title": "المقدمة", "startVerse": 1}]
    current_chapter = "المقدمة"
    pending_heading: str | None = None
    sep_re = re.compile(r"\s*(?:\.{3}|…|۞)\s*")

    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or MARKER_RE.match(line) or STARS_RE.match(line):
            continue
        if line.startswith("تم بحمد الله"):
            continue
        m = VERSE_RE.match(line)
        if m:
            num = int(m.group(1).translate(ARABIC_DIGITS))
            body = m.group(2).strip()
            if pending_heading:
                current_chapter = pending_heading
                if chapters[-1]["title"] == "المقدمة" and num == 1:
                    chapters[-1]["title"] = current_chapter
                else:
                    chapters.append({"title": current_chapter, "startVerse": num})
                pending_heading = None
            parts = sep_re.split(body, maxsplit=1)
            sadr = parts[0].strip()
            ajuz = parts[1].strip() if len(parts) > 1 else ""
            if not ajuz and matn_id == "shatibiyyah":
                if num == 107 and "فَلاَ" in sadr:
                    sadr, ajuz = sadr.split("فَلاَ", 1)
                    ajuz = "فَلاَ" + ajuz
                elif num == 444 and "وَماَ" in sadr:
                    sadr, ajuz = sadr.split("وَماَ", 1)
                    ajuz = "وَماَ" + ajuz
                sadr, ajuz = sadr.strip(), ajuz.strip()
            verses.append({"n": num, "s": sadr, "a": ajuz, "c": current_chapter})
        else:
            cleaned = _clean_heading(line)
            if len(cleaned) >= 3:
                pending_heading = cleaned

    if len(chapters) > 1 and chapters[0]["startVerse"] == chapters[1]["startVerse"]:
        chapters.pop(0)
    return verses, chapters


def parse_shamela_matn(folder_path: str) -> tuple[list[dict], list[dict]]:
    encoded = urllib.parse.quote(folder_path)
    raw_jsonl = fetch_text(f"{HF_BASE}/{encoded}/pages.jsonl")
    pages = [json.loads(line) for line in raw_jsonl.splitlines() if line.strip()]

    verses: list[dict] = []
    chapters: list[dict] = []
    current_chapter = "المقدمة"
    pending_heading: str | None = None
    sep_re = re.compile(r"\s*(?:\.{2,}|…|۞)\s*")
    seen_nums: set[int] = set()

    for page in pages:
        body = (page.get("body") or "").replace("\r\n", "\n").replace("\r", "\n")
        for raw_line in body.splitlines():
            line = raw_line.strip()
            if not line or STARS_RE.match(line) or line == "﷽":
                continue
            if line.startswith(("الكتاب:", "تَأْلِيفُ:", "ملحوظة:", "تم بحمد", "وَتَمَّتْ", "تمت ")):
                continue

            tm = TITLE_TAG_RE.search(line)
            if tm:
                heading = _clean_heading(tm.group(1))
                if len(heading) >= 3:
                    pending_heading = heading
                # Strip title tag to see if a verse sits on the same line
                rem = TITLE_TAG_RE.sub("", line).strip()
                rem = re.sub(r"^[0-9٠-٩\s\-–.]+$", "", rem).strip()
                if not rem:
                    continue
                line = rem

            line_plain = html.unescape(HTML_TAG_RE.sub("", line)).strip()
            # Clean trailing footnote marker like (1) or [1]
            line_plain = re.sub(r"\s*\([0-9٠-٩]+\)\s*$", "", line_plain).strip()
            m = VERSE_RE.match(line_plain)
            if m:
                num = int(m.group(1).translate(ARABIC_DIGITS))
                vbody = m.group(2).strip()
                if "..." not in vbody and "…" not in vbody and ".." not in vbody:
                    # Skip numbered chapter headings without verse separator
                    continue
                if num in seen_nums:
                    if (num + 1) not in seen_nums:
                        num += 1
                    else:
                        continue
                seen_nums.add(num)
                if pending_heading:
                    current_chapter = pending_heading
                    chapters.append({"title": current_chapter, "startVerse": num})
                    pending_heading = None
                elif not chapters:
                    chapters.append({"title": current_chapter, "startVerse": num})
                parts = sep_re.split(vbody, maxsplit=1)
                sadr = parts[0].strip()
                ajuz = parts[1].strip() if len(parts) > 1 else ""
                if sadr and ajuz:
                    verses.append({"n": num, "s": sadr, "a": ajuz, "c": current_chapter})

    verses.sort(key=lambda v: v["n"])
    # Ensure chapter startVerse matches an existing verse cleanly
    if not chapters and verses:
        chapters.append({"title": "المقدمة", "startVerse": verses[0]["n"]})
    return verses, chapters


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    mutoon = []

    qzta_specs = [
        {
            "id": "shatibiyyah",
            "title": "حرز الأماني ووجه التهاني (متن الشاطبية)",
            "author": "الإمام القاسم بن فيرُّه الشاطبي (ت 590 هـ)",
            "category": "qiraat",
            "description": "أصل القراءات السبع من طريق الشاطبية، منظومة لامية في القراءات والأصول والفرش.",
            "file": "shatibiyyah.txt",
        },
        {
            "id": "jazariyyah",
            "title": "المقدمة الجزرية فيما يجب على قارئ القرآن أن يعلمه",
            "author": "الإمام محمد بن محمد ابن الجزري (ت 833 هـ)",
            "category": "tajweed",
            "description": "أشهر منظومة في مخارج الحروف وصفاتها وأحكام التجويد والوقف والابتداء والرسم.",
            "file": "jazariyyah.txt",
        },
        {
            "id": "tuhfat_al_atfal",
            "title": "تحفة الأطفال والغلمان في تجويد القرآن",
            "author": "الشيخ سليمان بن حسين الجمزوري (ت بعد 1208 هـ)",
            "category": "tajweed",
            "description": "منظومة تعليمية ميسّرة في أحكام النون الساكنة والتنوين والميم والمدود.",
            "file": "tuhfat-al-atfal.txt",
        },
    ]

    for spec in qzta_specs:
        raw = fetch_text(f"{QZTA_BASE}/{spec['file']}")
        verses, chapters = parse_qzta_matn(raw, spec["id"])
        mutoon.append(
            {
                "id": spec["id"],
                "title": spec["title"],
                "author": spec["author"],
                "category": spec["category"],
                "description": spec["description"],
                "verseCount": len(verses),
                "chapters": chapters,
                "verses": verses,
            }
        )
        print(f"{spec['id']}: {len(verses)} verses, {len(chapters)} chapters")

    shamela_specs = [
        {
            "id": "durrah",
            "title": "الدرة المضية في القراءات الثلاث المتممة للعشر",
            "author": "الإمام محمد بن محمد ابن الجزري (ت 833 هـ)",
            "category": "qiraat",
            "description": "منظومة متمّمة للشاطبية في قراءات الأئمة الثلاثة: أبي جعفر ويعقوب وخلف العاشر.",
            "folder": "05__التجويد-والقراءات/2831__الدرة-المضية-في-القراءات-الثلاث-المتتمة-للعشر",
        },
        {
            "id": "tayyibah",
            "title": "متن طيبة النشر في القراءات العشر",
            "author": "الإمام محمد بن محمد ابن الجزري (ت 833 هـ)",
            "category": "qiraat",
            "description": "الأرجوزة الجامعة لأصول وفرش القراءات العشر الكبرى وطرقها المتواترة.",
            "folder": "05__التجويد-والقراءات/2838__متن-طيبة-النشر-في-القراءات-العشر",
        },
    ]

    for spec in shamela_specs:
        verses, chapters = parse_shamela_matn(spec["folder"])
        mutoon.append(
            {
                "id": spec["id"],
                "title": spec["title"],
                "author": spec["author"],
                "category": spec["category"],
                "description": spec["description"],
                "verseCount": len(verses),
                "chapters": chapters,
                "verses": verses,
            }
        )
        print(f"{spec['id']}: {len(verses)} verses, {len(chapters)} chapters")

    bundle = {
        "schemaVersion": 2,
        "sources": [
            "QZTA/qiraat-api (Shatibiyyah, Jazariyyah, Tuhfat al-Atfal)",
            "AuthenticIlm/Shamela4_Full_DB — MIT (Durrah, Tayyibah)",
        ],
        "mutoon": mutoon,
    }
    payload = json.dumps(bundle, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(OUT_FILE, "wb", compresslevel=9) as fh:
        fh.write(payload)

    print(
        f"Wrote {OUT_FILE} | raw={len(payload)/1024:.1f} KB | "
        f"gz={OUT_FILE.stat().st_size/1024:.1f} KB"
    )


if __name__ == "__main__":
    main()
