#!/usr/bin/env python3
"""Build assets/data/hadith/ from HadeethEnc.com's SQLite exports.

Usage:
    python3 tool/sync_hadith.py path/to/ar.sqlite path/to/en.sqlite
    python3 tool/sync_hadith.py            # downloads both from hadeethenc.com

The source's terms: the hadith text is never changed, "HadeethEnc.com", the
grade and the attribution are shown beside every hadith, the version is kept,
and access is free. So the only edit made here is removing carriage returns and
zero-width characters (and outer white space).

Only hadiths graded sahih or hasan (and their qualified forms) are kept; weak,
mixed, partial and unruled ones are left out and listed on stdout.

The daily card's reviewed ids live in tool/data/daily_hadith_ids.json and are
checked against the result: the script fails rather than ship a bad pool.
"""

import io
import json
import re
import sqlite3
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "data" / "hadith"
POOLS = ROOT / "tool" / "data" / "daily_hadith_ids.json"
URL = "https://hadeethenc.com/downloads/sqlite/{}.sqlite.zip"

# Hadiths per text file. The app computes a hadith's file from its position in
# the index, so both sides must agree; it is written into the index.
CHUNK = 200

ZERO_WIDTH = re.compile("[\r\u200b-\u200f\u2028\u2060\ufeff]")

# A grade must open like a ruling of sahih or hasan ...
ALLOWED = re.compile(
    r"^(صحيح|صحيحان|صحيحة|حسن|إسناده (صحيح|حسن)|سنده صحيح|صححه"
    r"|قال (النووي|الترمذي): (بإسناد )?(حديث )?(صحيح|حسن)"
    r"|الحديثان صحيحان|الآثار صحيحة|حديث )"
)
# ... and must not say part of it is weak, cut a part out, or decline to rule.
REFUSED = re.compile(
    r"ضعيف|موضوع|منكر|دون |إلا \(|لم نجد له حكم|لم يتعقبه|رجال الصحيح"
)


def clean(value):
    return ZERO_WIDTH.sub("", value or "").strip()


def allowed(grade):
    return bool(ALLOWED.match(grade)) and not REFUSED.search(grade)


def fetch(lang, folder):
    print(f"downloading {URL.format(lang)}")
    request = urllib.request.Request(
        URL.format(lang), headers={"User-Agent": "hadith-sync"}
    )
    with urllib.request.urlopen(request, timeout=300) as response:
        payload = response.read()
    with zipfile.ZipFile(io.BytesIO(payload)) as archive:
        name = next(n for n in archive.namelist() if n.endswith(".sqlite"))
        path = Path(folder) / f"{lang}.sqlite"
        path.write_bytes(archive.read(name))
    return path


def open_db(path):
    db = sqlite3.connect(f"file:{Path(path).resolve()}?mode=ro", uri=True)
    db.row_factory = sqlite3.Row
    return db


def json_list(raw):
    if not raw:
        return []
    value = json.loads(raw)
    return value if isinstance(value, list) else []


def write(path, data):
    path.write_text(
        json.dumps(data, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )


def main(argv):
    if len(argv) == 3:
        ar_path, en_path = argv[1], argv[2]
        build(open_db(ar_path), open_db(en_path))
    elif len(argv) == 1:
        with tempfile.TemporaryDirectory() as folder:
            build(open_db(fetch("ar", folder)), open_db(fetch("en", folder)))
    else:
        sys.exit(__doc__)


def build(ar, en):
    english = {r["id"]: r for r in en.execute("select * from hadeeths")}
    en_cats = {r["id"]: clean(r["title"]) for r in en.execute("select * from categories")}

    links = {}
    for row in ar.execute("select category_id, hadeeth_id from category_hadeeth"):
        links.setdefault(row["hadeeth_id"], set()).add(row["category_id"])

    kept, excluded = [], []
    for row in ar.execute("select * from hadeeths order by id"):
        grade = clean(row["grade"])
        if allowed(grade) and clean(row["hadeeth"]):
            kept.append(row)
        else:
            excluded.append((row["id"], grade.replace("\n", " ")[:120]))

    grades, attributions = [], []

    def intern(table, pair):
        if pair not in table:
            table.append(pair)
        return table.index(pair)

    items, ar_chunks, en_chunks = [], [], []
    for position, row in enumerate(kept):
        ident = row["id"]
        other = english.get(ident)
        if other is not None and not clean(other["hadeeth"]):
            other = None
        items.append(
            [
                ident,
                clean(row["title"]),
                clean(other["title"]) if other else "",
                sorted(links.get(ident, ())),
                intern(grades, [clean(row["grade"]), clean(other["grade"]) if other else ""]),
                intern(
                    attributions,
                    [clean(row["attribution"]), clean(other["attribution"]) if other else ""],
                ),
                row["version"],
            ]
        )
        if position % CHUNK == 0:
            ar_chunks.append({})
            en_chunks.append({})
        text = {"t": clean(row["hadeeth"]), "e": clean(row["explanation"])}
        hints = [clean(h) for h in json_list(row["hints"]) if clean(h)]
        words = [
            [clean(w.get("word")), clean(w.get("meaning"))]
            for w in json_list(row["words_meanings"])
            if clean(w.get("word")) and clean(w.get("meaning"))
        ]
        if hints:
            text["h"] = hints
        if words:
            text["w"] = words
        ar_chunks[-1][str(ident)] = text
        if other:
            en_chunks[-1][str(ident)] = {
                "t": clean(other["hadeeth"]),
                "e": clean(other["explanation"]),
            }

    # Only topics that still hold a hadith, directly or below.
    cats = {r["id"]: r for r in ar.execute("select * from categories")}
    used = set()
    for item in items:
        for cat in item[3]:
            while cat in cats and cat not in used:
                used.add(cat)
                cat = cats[cat]["parent_id"]
    categories = [
        [i, cats[i]["parent_id"], clean(cats[i]["title"]), en_cats.get(i, "")]
        for i in sorted(used)
    ]

    pools = load_pools(kept)

    OUT.mkdir(parents=True, exist_ok=True)
    for stale in OUT.glob("*.json"):
        stale.unlink()
    write(
        OUT / "index.json",
        {
            "source": "HadeethEnc.com",
            "chunk": CHUNK,
            "categories": categories,
            "grades": grades,
            "attributions": attributions,
            "items": items,
            "daily": pools,
        },
    )
    for number, (a, e) in enumerate(zip(ar_chunks, en_chunks)):
        write(OUT / f"ar_{number:02d}.json", a)
        write(OUT / f"en_{number:02d}.json", e)

    report(len(kept), sum(1 for i in items if i[2]), excluded, pools)


def load_pools(kept):
    by_id = {row["id"]: row for row in kept}
    raw = json.loads(POOLS.read_text(encoding="utf-8"))
    pools = {k: v for k, v in raw.items() if not k.startswith("_")}
    problems = []
    for name, ids in pools.items():
        limit = 220 if name == "general" else 300
        if len(ids) != len(set(ids)):
            problems.append(f"{name}: repeated id")
        for ident in ids:
            row = by_id.get(ident)
            if row is None:
                problems.append(f"{name}: {ident} is missing or excluded")
            elif len(clean(row["hadeeth"])) > limit:
                problems.append(f"{name}: {ident} is longer than {limit}")
            elif clean(row["grade"]) != "صحيح" and name == "general":
                problems.append(f"{name}: {ident} is not plainly sahih")
    if problems:
        sys.exit("daily pools:\n  " + "\n  ".join(problems))
    return pools


def report(kept, with_english, excluded, pools):
    print(f"kept {kept} hadiths ({with_english} with English)")
    print(f"excluded {len(excluded)}:")
    for ident, grade in excluded:
        print(f"  {ident}: {grade}")
    print("daily pools: " + ", ".join(f"{k}={len(v)}" for k, v in pools.items()))
    raw = zipped = 0
    for prefix in ("index", "ar_", "en_"):
        buffer = io.BytesIO()
        size = 0
        with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
            for path in sorted(OUT.glob(f"{prefix}*.json")):
                size += path.stat().st_size
                z.write(path, path.name)
        print(f"{prefix:6} {size / 1e6:6.2f} MB, zipped {len(buffer.getvalue()) / 1e6:5.2f} MB")
        raw += size
        zipped += len(buffer.getvalue())
    print(f"total  {raw / 1e6:6.2f} MB, zipped {zipped / 1e6:5.2f} MB")


if __name__ == "__main__":
    main(sys.argv)
