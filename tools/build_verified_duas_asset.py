"""Builds assets/duas/verified_duas_dorar.json.gz from two MIT-licensed datasets:
1. AhmedElTabarani/duaa-of-magmu-azkar-book (MIT) — verified via Dorar.net,
   strictly filtered to Quranic / Quran-derived / Sahih or Hasan hadith entries.
2. Seen-Arabic/Morning-And-Evening-Adhkar-DB (MIT) — 34 Morning/Evening adhkar
   with fadl (virtue), full source citation, and vocabulary explanations.
"""
import gzip
import json
from pathlib import Path

SRC_DIR = Path("build/duas_src")
OUT_FILE = Path("assets/duas/verified_duas_dorar.json.gz")

AUTHENTIC_KEYWORDS = ("صحيح", "حسن", "جيد", "قوي")
EXCLUDE_KEYWORDS = ("ضعيف", "موضوع", "منكر", "باطل", "غريب من هذا الوجه", "سكت عنه", "لا أصل")


def is_verified_authentic(grade: str) -> bool:
    if not grade:
        return False
    g = grade.strip()
    if g == "ضعيف" or g.startswith("ضعيف") or "موضوع" in g or "منكر" in g or "باطل" in g:
        return False
    if "سكت عنه" in g:
        return False
    if g == "غريب" or g == "غريب من هذا الوجه":
        return False
    if any(k in g for k in ("صحيح دون قوله",)):
        # Has an exception clause — keep only pure authentic/hasan grades for 100% strictness
        return False
    return any(k in g for k in AUTHENTIC_KEYWORDS)


def pick_best_source(sources: list):
    """Picks the highest-authority authentic source (preferring Bukhari/Muslim, then Sahih, then Hasan)."""
    valid = [s for s in sources if is_verified_authentic(s.get("grade") or "")]
    if not valid:
        return None

    def rank(s: dict) -> int:
        book = s.get("book") or ""
        grade = s.get("grade") or ""
        score = 0
        if "البخاري" in book and "مسلم" in book:
            score += 40
        elif "البخاري" in book:
            score += 35
        elif "مسلم" in book:
            score += 30
        if "صحيح" in grade:
            score += 20
        elif "حسن" in grade:
            score += 10
        return score

    valid.sort(key=rank, reverse=True)
    return valid[0]


def build():
    magmu_raw = json.loads((SRC_DIR / "magmu_azkar.json").read_text(encoding="utf-8-sig"))
    verified_duas = []
    excluded_duas = []

    for x in magmu_raw:
        dtype = x.get("type") or "hadith"
        text = (x.get("text") or "").strip()
        if not text:
            continue

        if dtype in ("quran", "quran-derived"):
            qs = x.get("quranSource") or {}
            surah = (qs.get("surah") or {}).get("name") or ""
            surah_num = (qs.get("surah") or {}).get("number")
            ayah = qs.get("ayah") or {}
            a_from = ayah.get("from")
            a_to = ayah.get("to")
            ref_label = (x.get("footnote") or "").strip()
            if surah and a_from:
                range_str = f"{a_from}" if a_from == a_to or not a_to else f"{a_from}-{a_to}"
                ref_label = f"سورة {surah} • آية {range_str}"
            verified_duas.append({
                "id": x["id"],
                "type": dtype,
                "t": text,
                "src": ref_label,
                "sn": surah_num,
                "g": "قرآن كريم" if dtype == "quran" else "مقتبس من القرآن",
            })
        else:
            best = pick_best_source(x.get("hadithSources") or [])
            if best is None:
                excluded_duas.append((x["id"], text[:50], [h.get("grade") for h in (x.get("hadithSources") or [])]))
                continue
            verified_duas.append({
                "id": x["id"],
                "type": "hadith",
                "t": text,
                "rawi": (best.get("rawi") or "").strip(),
                "mohdith": (best.get("mohdith") or "").strip(),
                "book": (best.get("book") or "").strip(),
                "num": str(best.get("numberOrPage") or "").strip(),
                "g": (best.get("grade") or "").strip().strip("[]"),
                "tk": (best.get("takhrij") or best.get("footnote") or "").strip(),
                "src": (x.get("footnote") or "").strip(),
            })

    seen_raw = json.loads((SRC_DIR / "seen_morning_evening_ar.json").read_text(encoding="utf-8-sig"))
    morning_evening = []
    for item in seen_raw:
        content = (item.get("content") or "").strip()
        if not content:
            continue
        morning_evening.append({
            "id": item.get("order") or len(morning_evening) + 1,
            "t": content,
            "c": int(item.get("count") or 1),
            "cd": (item.get("count_description") or "").strip(),
            "f": (item.get("fadl") or "").strip(),
            "src": (item.get("source") or "").strip(),
            "ht": (item.get("hadith_text") or "").strip(),
            "v": (item.get("explanation_of_hadith_vocabulary") or "").strip(),
            "tp": int(item.get("type") or 0),  # 0=both, 1=morning, 2=evening (if present)
        })

    # Also record the 4 famous scholarly verification notes on Hisn al-Muslim
    audit_notes = [
        {
            "title": "زيادة «إنك لا تخلف الميعاد» بعد الأذان",
            "detail": "أصل دعاء الأذان ثابت في صحيح البخاري بدون هذه الزيادة؛ وقد ضعّف زيادة «إنك لا تخلف الميعاد» الإمام الألباني وغيره ووصفوها بالشاذة.",
        },
        {
            "title": "حديث «اللهم إني أصبحت أشهدك وأشهد حملة عرشك...»",
            "detail": "رواه أبو داود وغيره وضعّفه الشيخ الألباني في ضعيف أبي داود؛ ويغني عنه ما صح في الصحيحين كسيد الاستغفار وآية الكرسي.",
        },
        {
            "title": "زيادة «بسم الله» قبل دعاء دخول الخلاء",
            "detail": "أصل الاستعاذة «اللهم إني أعوذ بك من الخبث والخبائث» متفق عليه في الصحيحين، أما زيادة «بسم الله» في أوله فضعّفها جمع من المحققين.",
        },
        {
            "title": "حديث «بسم الله ولجنا، وبسم الله خرجنا...» عند دخول المنزل",
            "detail": "أخرجه أبو داود وفي سنده انقطاع؛ وضعّفه جمع من المحققين. والثابت في الصحيح التسمية عند الطعام وإلقاء السلام عند دخول البيت.",
        },
    ]

    payload = {
        "sources": {
            "duas": "مجموع الأذكار للقحطاني + توثيق الدرر السنية (github.com/AhmedElTabarani/duaa-of-magmu-azkar-book, MIT)",
            "morning_evening": "قاعدة بيانات أذكار الصباح والمساء (github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB, MIT)",
        },
        "duas": verified_duas,
        "morning_evening": morning_evening,
        "audit_notes": audit_notes,
    }

    OUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with gzip.open(OUT_FILE, "wb", compresslevel=9) as f:
        f.write(raw)

    counts = {}
    for d in verified_duas:
        counts[d["type"]] = counts.get(d["type"], 0) + 1
    print(f"verified_duas={len(verified_duas)} breakdown={counts} excluded={len(excluded_duas)}")
    print(f"morning_evening={len(morning_evening)} types={set(m['tp'] for m in morning_evening)}")
    print(f"raw={len(raw)/1024:.0f}KB gz={OUT_FILE.stat().st_size/1024:.0f}KB")
    for e in excluded_duas:
        print("  EXCLUDED:", e)


if __name__ == "__main__":
    build()
