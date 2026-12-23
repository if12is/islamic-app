#!/usr/bin/env python3
"""Build the source / grade / explanation data of the azkar from HadeethEnc.com.

The mapping (which hadith belongs to which dhikr) is reviewed by hand and lives
in tool/data/azkar_hadith_map.json. This script only copies database fields,
verbatim, and refuses to run if a mapping no longer holds.

    python3 -I tool/sync_azkar_sources.py --ar path/ar.sqlite --en path/en.sqlite

Writes assets/data/azkar_sources.json, the test fixture of the copied rows and
docs/AZKAR_SOURCES_REVIEW.md. Source: https://hadeethenc.com
"""
import argparse
import hashlib
import json
import re
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAP = ROOT / "tool/data/azkar_hadith_map.json"
AZKAR = ROOT / "assets/data/azkar.json"
OUT = ROOT / "assets/data/azkar_sources.json"
FIXTURE = ROOT / "test/fixtures/azkar_sources_rows.json"
REVIEW = ROOT / "docs/AZKAR_SOURCES_REVIEW.md"

GRADES = {"صحيح", "حسن", "صحيح لغيره", "حسن لغيره", "حسن صحيح"}
RELATIONS = {"same context": "الموضع نفسه", "wording only": "اللفظ فقط"}
MARKS = re.compile("[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]")


def text_hash(text: str, count: int) -> str:
    """Same as azkarTextHash in lib/features/azkar/domain/azkar_source.dart."""
    letters = re.sub("[^\u0621-\u064a]", "", MARKS.sub("", text))
    return hashlib.sha1(f"{letters}|{count}".encode()).hexdigest()[:12]


def rows(path: str, ids: set, columns: str) -> dict:
    db = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    marks = ",".join("?" * len(ids))
    query = f"select id, {columns} from hadeeths where id in ({marks})"
    names = [c.strip() for c in columns.split(",")]
    return {r[0]: dict(zip(names, r[1:])) for r in db.execute(query, sorted(ids))}


def references_agree(reference: str, attribution: str) -> bool:
    """True when every collection the app names is in the attribution."""
    def fold(s):
        s = MARKS.sub("", s)
        for a, b in (("أ", "ا"), ("إ", "ا"), ("ة", "ه"), ("ى", "ي")):
            s = s.replace(a, b)
        return s

    ref, att = fold(reference), fold(attribution)
    if "متفق عليه" in att:
        att += " البخاري مسلم"
    names = ["البخاري", "مسلم", "داود", "الترمذي", "احمد", "ماجه", "النسائي"]
    named = [n for n in names if n in ref]
    return bool(named) and all(n in att for n in named)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ar", required=True, help="HadeethEnc ar.sqlite")
    parser.add_argument("--en", required=True, help="HadeethEnc en.sqlite")
    args = parser.parse_args()

    mapping = json.loads(MAP.read_text(encoding="utf-8"))
    azkar = json.loads(AZKAR.read_text(encoding="utf-8"))
    items = {f"{c['id']}:{a['id']}": a for c in azkar["categories"] for a in c["azkar"]}
    ids = {m["hadithId"] for m in mapping["items"].values()}
    ar = rows(args.ar, ids, "version, hadeeth, grade, attribution, explanation")
    en = rows(args.en, ids, "grade, attribution, explanation")

    errors = []
    out = {}
    for ref, m in mapping["items"].items():
        item, row = items.get(ref), ar.get(m["hadithId"])
        if item is None or row is None:
            errors.append(f"{ref}: dhikr or hadith {m['hadithId']} is missing")
            continue
        if text_hash(item["textAr"], item.get("count", 1)) != m["textHash"]:
            errors.append(f"{ref}: the dhikr changed, review it again")
        if row["grade"].strip() not in GRADES:
            errors.append(f"{ref}: grade {row['grade']!r} is not accepted")
        if m["relation"] not in RELATIONS:
            errors.append(f"{ref}: unknown relation {m['relation']!r}")
        reference = (item.get("reference") or "").strip()
        if reference and not reference.startswith("سورة"):
            if not references_agree(reference, row["attribution"]):
                errors.append(
                    f"{ref}: reference {reference!r} disagrees with {row['attribution']!r}"
                )
        entry = {
            "hadithId": m["hadithId"],
            "version": row["version"],
            "textHash": m["textHash"],
            "relation": m["relation"],
            "grade": row["grade"],
            "attribution": row["attribution"],
            "explanation": row["explanation"],
        }
        english = en.get(m["hadithId"])
        if english:
            entry["en"] = {k: v for k, v in english.items() if v}
        out[ref] = entry

    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1

    dump = lambda data: json.dumps(data, ensure_ascii=False, indent=1) + "\n"
    OUT.write_text(dump({"source": "HadeethEnc.com", "items": out}), encoding="utf-8")
    FIXTURE.parent.mkdir(parents=True, exist_ok=True)
    FIXTURE.write_text(
        dump(
            {
                "ar": {str(k): {f: v for f, v in r.items() if f != "hadeeth"} for k, r in ar.items()},
                "en": {str(k): v for k, v in en.items()},
            }
        ),
        encoding="utf-8",
    )
    REVIEW.write_text(review(mapping, items, ar), encoding="utf-8")
    print(f"{len(out)} azkar, {len(ids)} hadiths")
    return 0


def start(text: str) -> str:
    words = text.replace("((", "").replace("))", "").replace("|", " ").split()
    return " ".join(words[:8]) + ("…" if len(words) > 8 else "")


def cell(text: str) -> str:
    return " ".join(text.split()).replace("|", "/")


def review(mapping: dict, items: dict, ar: dict) -> str:
    accepted = mapping["items"]
    lines = [
        "# مراجعة مصادر الأذكار (HadeethEnc.com)",
        "",
        "هذا الملف يولّده `tool/sync_azkar_sources.py` من `tool/data/azkar_hadith_map.json`.",
        "المصدر والحكم والشرح منقولة حرفيًا من قاعدة HadeethEnc، ونصوص الأذكار لم تتغير.",
        "«اللفظ فقط» تعني أن الحديث مصدر لِلَفظ الذكر، وليس فيه تخصيص هذا الموضع.",
        "",
        f"## المقبول ({len(accepted)})",
        "",
        "| الرقم | أول الذكر | المصدر | الحكم | الحديث | العلاقة | السبب |",
        "|---|---|---|---|---|---|---|",
    ]
    for ref, m in accepted.items():
        row = ar[m["hadithId"]]
        lines.append(
            f"| `{ref}` | {start(items[ref]['textAr'])} | {cell(row['attribution'])} "
            f"| {row['grade']} | {m['hadithId']} | {RELATIONS[m['relation']]} | {m['reason']} |"
        )
    lines += ["", "## ما رُفض للشك", "", "| الأرقام | أول الذكر | الحديث المرشح | السبب |", "|---|---|---|---|"]
    for r in mapping["rejected"]:
        lines.append(
            f"| {'، '.join(f'`{x}`' for x in r['refs'])} | {start(items[r['refs'][0]]['textAr'])} "
            f"| {r['hadithId'] or '—'} | {r['reason']} |"
        )
    lines += ["", "## تعارض مع مراجع التطبيق أو أعداده (للمالك)", ""]
    lines += [f"- {n}" for n in mapping["ownerNotes"]]
    lines += [
        "",
        "بقية الأذكار لم يُوجد لها في القاعدة حديث يحتوي لفظها، أو هي آيات قرآنية تبقى مراجعها كما هي.",
        "",
    ]
    return "\n".join(lines)


if __name__ == "__main__":
    sys.exit(main())
