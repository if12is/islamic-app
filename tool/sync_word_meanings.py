#!/usr/bin/env python3
"""Builds assets/data/word_meanings.json: the meanings of the Quran's unusual
words, from «السراج في بيان غريب القرآن» as published by QuranEnc.com.

    python3 tool/sync_word_meanings.py            # download the latest version
    python3 tool/sync_word_meanings.py seraj.csv  # or use a file on disk

Every meaning is tied to the word's place in the Hafs text the app shows (the
`quran` package), so the reader can mark that word and open its meaning. The
texts are copied as published: QuranEnc's terms forbid changing them and ask
for the version number, which is kept in the file.

Format: {"version": "1.0.1", "verses": {"18:45": [[start, count, word, meaning], …]}}
`start` and `count` are positions in `verseText.split(' ')`; start is -1 for a
word that could not be placed, which is then listed but not marked.
"""
import csv
import io
import json
import re
import sys
import urllib.request
from pathlib import Path

root = Path(__file__).resolve().parent.parent
target = root / "assets/data/word_meanings.json"
KEY = "arabic_seraj"
AGENT = {"User-Agent": "fajr-tools/1.0"}


def fetch(url: str) -> bytes:
    with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=60) as r:
        return r.read()


def load_quran() -> dict:
    lock = (root / "pubspec.lock").read_text(encoding="utf-8")
    version = re.search(r'\n  quran:\n.*?version: "([^"]+)"', lock, re.S)[1]
    source = (Path.home() / f".pub-cache/hosted/pub.dev/quran-{version}/lib/quran_text.dart").read_text(encoding="utf-8")
    verses = {}
    for surah in re.finditer(r"\n  (\d+): \{(.*?)\n  \}", source, re.S):
        for ayah in re.finditer(r"(\d+):\s*'(.*?)'", surah[2], re.S):
            verses[(int(surah[1]), int(ayah[1]))] = ayah[2]
    assert len(verses) == 6236, len(verses)
    basmala = verses[(1, 1)].strip()
    for (s, a), text in verses.items():  # as QuranLocalService.stripLeadingBasmala
        if a == 1 and s not in (1, 9) and text.startswith(basmala):
            verses[(s, a)] = text[len(basmala):].lstrip()
    return verses


def norm(text: str) -> str:
    text = re.sub("[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640\u200b-\u200f]", "", text)
    text = re.sub("[أإآٱ]", "ا", text).replace("ى", "ي").replace("ئ", "ي").replace("ؤ", "و")
    return re.sub("[^\u0621-\u064a]", "", text.replace("ء", "").replace("ة", "ه"))


def loose(text: str) -> str:
    """Spelling differences between the two editions: alefs, doubled waw and
    yaa around a hamza, and the open and closed taa."""
    text = re.sub("ت$", "ه", norm(text)).replace("ا", "")
    return re.sub("([وي])[وي]*", "و", text)


def place(words, tokens, cursor):
    real = [i for i, t in enumerate(tokens) if norm(t)]
    for fold in (norm, loose):
        want = [fold(w) for w in words]
        hits = [
            real[i : i + len(want)]
            for i in range(len(real) - len(want) + 1)
            if [fold(tokens[j]) for j in real[i : i + len(want)]] == want
        ]
        if hits:
            # The book follows the verse, so of two equal words take the one
            # after the entry before.
            hit = next((h for h in hits if h[0] >= cursor), hits[0])
            return hit[0], hit[-1] - hit[0] + 1
    return None


def main() -> None:
    if len(sys.argv) > 1:
        raw = Path(sys.argv[1]).read_bytes()
        version = re.search(rb"\(v([\d.]+)-csv", raw)[1].decode()
    else:
        info = json.loads(fetch(f"https://quranenc.com/api/v1/translations/updates?key={KEY}"))
        version = info["version"]
        raw = fetch(f"https://quranenc.com/downloads/csv/{KEY}_v{version}-csv.1.csv")
    quran = load_quran()
    text = raw.decode("utf-8-sig")
    rows = list(csv.reader(io.StringIO(text[text.index("id,sura,aya,"):])))[1:]
    assert len(rows) == 6236, len(rows)

    verses, unplaced, total, clash = {}, [], 0, 0
    for _, s, a, body, *_ in rows:
        s, a = int(s), int(a)
        tokens = quran[(s, a)].split(" ")
        cursor, entries, taken = 0, [], set()
        for line in filter(None, (l.strip() for l in body.split("\n"))):
            word, meaning = (p.strip() for p in line.split(":", 1))
            total += 1
            hit = place(word.split(), tokens, cursor)
            if hit and taken & set(range(hit[0], hit[0] + hit[1])):
                clash += 1
                hit = None
            if hit:
                cursor = hit[0] + hit[1]
                taken |= set(range(*(hit[0], cursor)))
            else:
                unplaced.append(f"{s}:{a} {word}")
            entries.append([*(hit or (-1, 0)), word, meaning])
        if entries:
            verses[f"{s}:{a}"] = entries
    target.write_text(
        json.dumps({"key": KEY, "version": version, "source": "QuranEnc.com", "verses": verses},
                   ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"v{version}: {total} meanings in {len(verses)} verses, {target.stat().st_size} bytes")
    print(f"not placed: {len(unplaced)} (overlapping: {clash})", *unplaced, sep="\n  ")


main()
