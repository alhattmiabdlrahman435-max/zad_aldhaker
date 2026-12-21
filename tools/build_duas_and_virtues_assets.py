"""Builds offline gzipped JSON bundles for Duas (Hisn al-Muslim, MIT) and Virtues (Sahihayn + Nawawi + Qudsi, Unlicense)."""
import gzip
import json
import re
from pathlib import Path

SRC_DIR = Path("build/duas_src")
OUT_DIR = Path("assets/duas")


def classify_hisn_chapter(title: str) -> str:
    t = re.sub(r"[\u064B-\u065F\u0670\u0640]", "", title)
    if any(w in t for w in ("الصباح", "المساء", "النوم", "الاستيقاظ", "الفزع", "الرؤيا")):
        return "daily"
    if any(w in t for w in ("الصلاة", "التشهد", "الركوع", "السجود", "الأذان", "المسجد", "الوضوء", "الاستفتاح", "القنوت", "الوتر", "الاستخارة", "السلام")):
        return "prayer"
    if any(w in t for w in ("الكرب", "الهم", "الحزن", "المريض", "الوجع", "المصيبة", "الدين", "العدو", "السلطان", "الشيطان", "الوسوسة", "العين", "الميت", "الجنازة", "القبور", "التعزية", "الغضب", "فزع")):
        return "distress"
    if any(w in t for w in ("السفر", "المسافر", "الدابة", "القرية", "السوق", "المطر", "الريح", "الرعد", "الهلال", "الاستسقاء", "السحاب")):
        return "travel_nature"
    if any(w in t for w in ("الحج", "العمرة", "عرفة", "الركن", "الصفا", "المروة", "المشعر", "الجمار", "الأضحية")):
        return "hajj"
    if any(w in t for w in ("المنزل", "البيت", "الخلاء", "الثوب", "الطعام", "الأكل", "الضيف", "الصائم", "الإفطار", "العطاس", "المتزوج", "الزواج", "المولود", "الأولاد", "المجلس")):
        return "home_life"
    return "dhikr_general"


def build_hisn():
    raw_map = json.loads((SRC_DIR / "asellam_hisn.json").read_text(encoding="utf-8"))
    chapters = []
    total_items = 0
    cid = 0
    for title, body in raw_map.items():
        adhkar = body.get("Adhkar") or []
        items = []
        for idx, a in enumerate(adhkar, start=1):
            txt = (a.get("Text") or "").strip()
            if not txt:
                continue
            cnt = a.get("Count")
            try:
                cnt_int = int(cnt) if cnt is not None else 1
            except (ValueError, TypeError):
                cnt_int = 1
            if cnt_int < 1:
                cnt_int = 1
            ref = (a.get("Reference") or "").strip()
            items.append({
                "i": idx,
                "t": txt,
                "c": cnt_int,
                "r": ref,
            })
        if not items:
            continue
        cid += 1
        total_items += len(items)
        chapters.append({
            "id": cid,
            "title": title.strip(),
            "cat": classify_hisn_chapter(title),
            "items": items,
        })

    payload = {
        "source": "حصن المسلم من أذكار الكتاب والسنة — سعيد بن علي بن وهف القحطاني",
        "dataset": "github.com/asellam/HisnElMuslim (MIT)",
        "chapters": chapters,
    }
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_file = OUT_DIR / "hisn_almuslim.json.gz"
    encoded = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(out_file, "wb", compresslevel=9) as f:
        f.write(encoded)
    print(f"hisn: chapters={len(chapters)} items={total_items} raw={len(encoded)/1024:.0f}KB gz={out_file.stat().st_size/1024:.0f}KB")


def extract_section_hadiths(data: dict, section_ids: list, book_ar: str, grade_ar: str):
    items = []
    sec_Set = {int(s) for s in section_ids}
    for h in data.get("hadiths", []):
        ref = h.get("reference") or {}
        if ref.get("book") in sec_Set:
            txt = (h.get("text") or "").strip()
            if not txt:
                continue
            num = h.get("arabicnumber") or h.get("hadithnumber")
            items.append({
                "n": str(num),
                "t": txt,
                "s": f"{book_ar} • حديث رقم {num}",
                "g": grade_ar,
            })
    return items


def build_virtues():
    naw = json.loads((SRC_DIR / "ara-nawawi.json").read_text(encoding="utf-8"))
    qud = json.loads((SRC_DIR / "ara-qudsi.json").read_text(encoding="utf-8"))
    buk = json.loads((SRC_DIR / "ara-bukhari.json").read_text(encoding="utf-8"))
    mus = json.loads((SRC_DIR / "ara-muslim.json").read_text(encoding="utf-8"))

    collections = [
        {
            "id": "nawawi40",
            "title": "الأربعون النووية",
            "subtitle": "جوامع الكلم وأصول الدين للإمام يحيى بن شرف النووي",
            "source": "الأربعون النووية — الإمام النووي",
            "items": [
                {
                    "n": str(h.get("arabicnumber") or h.get("hadithnumber")),
                    "t": (h.get("text") or "").strip(),
                    "s": f"الأربعون النووية • الحديث {h.get('arabicnumber') or h.get('hadithnumber')}",
                    "g": "حديث معتمد في الأربعين النووية",
                }
                for h in naw.get("hadiths", [])
                if (h.get("text") or "").strip()
            ],
        },
        {
            "id": "qudsi40",
            "title": "الأحاديث القدسية الأربعون",
            "subtitle": "أحاديث قدسية مروية عن رب العزة جل جلاله مع تخريجها",
            "source": "الأحاديث القدسية الأربعون",
            "items": [
                {
                    "n": str(h.get("arabicnumber") or h.get("hadithnumber")),
                    "t": (h.get("text") or "").strip(),
                    "s": f"الأحاديث القدسية • الحديث {h.get('arabicnumber') or h.get('hadithnumber')}",
                    "g": "مخرّج في متنه",
                }
                for h in qud.get("hadiths", [])
                if (h.get("text") or "").strip()
            ],
        },
        {
            "id": "bukhari_duas",
            "title": "كتاب الدعوات — صحيح البخاري",
            "subtitle": "أحاديث الأدعية والأذكار المأثورة وفضلها من الجامع الصحيح",
            "source": "صحيح البخاري — كتاب الدعوات",
            "items": extract_section_hadiths(buk, [80], "صحيح البخاري (كتاب الدعوات)", "صحيح — رواه البخاري"),
        },
        {
            "id": "muslim_dhikr",
            "title": "فضل الذكر والدعاء والاستغفار — صحيح مسلم",
            "subtitle": "كتاب الذكر والدعاء والتوبة والاستغفار من المسند الصحيح",
            "source": "صحيح مسلم — كتاب الذكر والدعاء والتوبة والاستغفار",
            "items": extract_section_hadiths(mus, [48], "صحيح مسلم (كتاب الذكر والدعاء)", "صحيح — رواه مسلم"),
        },
        {
            "id": "bukhari_quran_virtues",
            "title": "فضائل القرآن الكريم — صحيح البخاري",
            "subtitle": "أحاديث فضل تلاوة القرآن وفضائل السور وحملته",
            "source": "صحيح البخاري — كتاب فضائل القرآن",
            "items": extract_section_hadiths(buk, [66], "صحيح البخاري (فضائل القرآن)", "صحيح — رواه البخاري"),
        },
        {
            "id": "bukhari_prayer_qadr",
            "title": "فضائل قيام الليل وليلة القدر والحرمين",
            "subtitle": "أبواب التهجد وفضل الصلاة في مكة والمدينة وفضل ليلة القدر والاعتكاف",
            "source": "صحيح البخاري — كتب التهجد وفضل ليلة القدر والاعتكاف",
            "items": extract_section_hadiths(buk, [19, 20, 32, 33], "صحيح البخاري", "صحيح — رواه البخاري"),
        },
        {
            "id": "sahihayn_riqaq_tawbah",
            "title": "الرقائق والتوبة وتزكية القلوب — الصحيحان",
            "subtitle": "كتاب الرقاق من البخاري وكتاب التوبة والرقائق من مسلم",
            "source": "صحيح البخاري (كتاب الرقاق) وصحيح مسلم (كتاب التوبة والرقاق)",
            "items": (
                extract_section_hadiths(buk, [81], "صحيح البخاري (كتاب الرقاق)", "صحيح — رواه البخاري")
                + extract_section_hadiths(mus, [49, 50], "صحيح مسلم (التوبة والرقاق)", "صحيح — رواه مسلم")
            ),
        },
        {
            "id": "muslim_birr_adab",
            "title": "فضائل البر والصلة وحسن الخلق — صحيح مسلم",
            "subtitle": "كتاب البر والصلة والآداب من صحيح الإمام مسلم",
            "source": "صحيح مسلم — كتاب البر والصلة والآداب",
            "items": extract_section_hadiths(mus, [45], "صحيح مسلم (البر والصلة والآداب)", "صحيح — رواه مسلم"),
        },
    ]

    total = sum(len(c["items"]) for c in collections)
    payload = {
        "dataset": "github.com/fawazahmed0/hadith-api (The Unlicense)",
        "collections": collections,
    }
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_file = OUT_DIR / "virtues_hadiths.json.gz"
    encoded = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(out_file, "wb", compresslevel=9) as f:
        f.write(encoded)
    print(f"virtues: collections={len(collections)} total_hadiths={total} raw={len(encoded)/1024:.0f}KB gz={out_file.stat().st_size/1024:.0f}KB")
    for c in collections:
        print(f"  - {c['id']}: {len(c['items'])} ({c['title']})")


if __name__ == "__main__":
    build_hisn()
    build_virtues()
