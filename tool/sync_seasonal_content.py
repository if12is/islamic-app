#!/usr/bin/env python3
"""Re-generates the text tables in lib/core/services/seasonal_content.dart from
test/fixtures/seasonal_texts_verified.json (the verified list).

    python3 tool/sync_seasonal_content.py [path/to/TEXTS_VERIFIED.json]

With a path, the fixture is refreshed from it first. Only items whose verdict is
"include" or "include-without-attribution" are written; "exclude" items never
reach the app. Run `flutter test test/seasonal_texts_test.dart` afterwards: it
fails if the Dart file and the JSON disagree.
"""
import json
import re
import shutil
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
fixture = root / "test/fixtures/seasonal_texts_verified.json"
target = root / "lib/core/services/seasonal_content.dart"

if len(sys.argv) > 1:
    shutil.copyfile(sys.argv[1], fixture)

data = json.loads(fixture.read_text(encoding="utf-8"))
KINDS = {"hadith": "hadith", "dua": "dua", "ruling": "ruling", "athar": "athar"}


def q(text: str) -> str:
    return '"' + (
        text.replace("\\", "\\\\").replace('"', '\\"').replace("$", "\\$").replace("\n", "\\n")
    ) + '"'


texts, refs = [], []
for item in data["items"]:
    if item["verdict"] == "exclude":
        continue
    if item["kind"] == "quran-ref":
        m = re.match(r"(\d+):(\d+)(?:-(\d+))?", item["ar"])
        surah, first, last = m.group(1), m.group(2), m.group(3) or m.group(2)
        refs.append(f"    '{item['id']}': SeasonalQuranRef(surah: {surah}, from: {first}, to: {last}),")
        continue
    grading = ",\n        ".join(q(g) for g in item["grading"])
    texts.append(
        f"""    '{item['id']}': SeasonalText(
      id: '{item['id']}',
      kind: SeasonalTextKind.{KINDS[item['kind']]},
      ar: {q(item['ar'])},
      en: {q(item['en'])},
      source: {q(item['source'])},
      grading: [
        {grading},
      ],
      attributed: {'true' if item['verdict'] == 'include' else 'false'},
    ),"""
    )

source = target.read_text(encoding="utf-8")
source = re.sub(
    r"(static const Map<String, SeasonalQuranRef> quranRefs = \{\n).*?(\n  \};)",
    lambda m: m.group(1) + "\n".join(refs) + m.group(2),
    source,
    flags=re.S,
)
source = re.sub(
    r"(static const Map<String, SeasonalText> all = \{\n).*?(\n  \};)",
    lambda m: m.group(1) + "\n".join(texts) + m.group(2),
    source,
    flags=re.S,
)
target.write_text(source, encoding="utf-8")
print(f"wrote {len(texts)} texts and {len(refs)} verse references")
