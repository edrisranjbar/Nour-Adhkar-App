"""Extract and verify fixed lines and reader text from DigitalKhatt's Old Madinah text.

Pass the pinned digitalkhatt-js checkout documented in docs/quran-madani-migration.md.
Use --check to compare instead of regenerating the bundled metadata.
"""

import argparse
import ast
import json
import re
import unicodedata
from collections import Counter
from pathlib import Path


ASSETS = Path(__file__).resolve().parents[1] / "app/src/main/assets/quran"
LAYOUT = ASSETS / "madani-lines.json"
READER_TEXT = ASSETS / "madani-display.txt"


def consonants(word):
    normalized = unicodedata.normalize("NFKD", word).replace("ٱ", "ا")
    return "".join(
        char for char in normalized
        if unicodedata.category(char).startswith("L") and char != "ـ"
    )


def read_verse_lines(lines, verses, reading):
    tokens = []
    lengths = Counter()
    verse_index = 0
    for line_number, line in lines:
        for token in re.findall(r"۝[٠-٩]+|[^\s۝]+", line):
            lengths[line_number] += 1
            if not token.startswith("۝"):
                tokens.append(token)
                continue

            if verse_index == len(verses) or not tokens:
                raise ValueError(f"Unexpected verse marker {token}")

            (surah, ayah), text = verses[verse_index]
            if int(token[1:]) != ayah:
                raise ValueError(f"Unexpected verse marker {token} at {(surah, ayah)}")
            source_text = " ".join(tokens)
            expected = consonants(text)
            if (surah, ayah) == (2, 72):
                # The older text encodes the hamza here as a combining mark.
                expected = expected.replace("درء", "در")
            if consonants(source_text) != expected:
                raise ValueError(f"Consonants differ at {(surah, ayah)}")

            reading.append(f"{surah}|{ayah}|{source_text}")
            tokens.clear()
            verse_index += 1

    if tokens or verse_index != len(verses):
        raise ValueError(f"Incomplete page starting at {verses[0][0]}")
    return lengths


def extract(checkout):
    source = checkout / "apps/site-angular/src/app/services"
    content = (source / "quran_text_old_madinah.ts").read_text(encoding="utf-8")
    pages = ast.literal_eval(content[content.index("["):content.rindex("]") + 1])
    service = (source / "qurantext.service.ts").read_text(encoding="utf-8")
    width_table = service.split("private oldMadinaLineWidths = new Map([", 1)[1].split("]);", 1)[0]
    narrow_lines = {(int(page), int(line)) for page, line in re.findall(r"(\d+) \* 15 \+ (\d+),", width_table)}

    index = json.loads((ASSETS / "page-index.json").read_text(encoding="utf-8"))
    corpus = {}
    for entry in (ASSETS / "kfgqpc-hafs.txt").read_text(encoding="utf-8").splitlines():
        if entry and not entry.startswith("#"):
            surah, ayah, text = entry.split("|", 2)
            corpus[int(surah), int(ayah)] = text
    if len(pages) != len(index) or len(pages) != 604 or len(corpus) != 6236:
        raise ValueError("Unexpected page or verse total")

    result = []
    reading = []
    seen = []
    surah_number = 0
    bismillah_count = 0
    for page, lines in enumerate(pages, 1):
        if len(lines) != (8 if page <= 2 else 15):
            raise ValueError(f"Unexpected line total on page {page}")

        verses = [
            (key, corpus[key])
            for section in index[str(page)]
            for ayah in range(section["a1"], section["a2"] + 1)
            for key in [(section["s"], ayah)]
        ]
        seen.extend(key for key, _ in verses)
        rows = []
        verse_lines = []
        for number, line in enumerate(lines, 1):
            if line.startswith("سُورَةُ"):
                surah_number += 1
                rows.append(f"s{line}")
            elif line.startswith("بِسْمِ ٱللَّهِ") and "۝" not in line:
                rows.append("b")
                bismillah_count += 1
            else:
                rows.append(number)
                verse_lines.append((number, line))

        counts = read_verse_lines(verse_lines, verses, reading)
        if set(counts) != {number for number, _ in verse_lines}:
            raise ValueError(f"Empty verse line on page {page}")
        result.append([
            (-counts[row] if page <= 2 or (page, row) in narrow_lines else counts[row])
            if isinstance(row, int) else row
            for row in rows
        ])
    if seen != sorted(corpus) or surah_number != 114 or bismillah_count != 112:
        raise ValueError("The page map must cover all verses, headings and Bismillahs")
    return result, reading


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkout", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    pages, reading = extract(args.checkout)
    layout = "[\n" + ",\n".join(json.dumps(page, ensure_ascii=False, separators=(",", ":")) for page in pages) + "\n]\n"
    text = "# DigitalKhatt Old Madinah reader text (MIT). Format: surah|ayah|text.\n" + "\n".join(reading) + "\n"
    for path, content in ((LAYOUT, layout), (READER_TEXT, text)):
        if args.check:
            if path.read_text(encoding="utf-8") != content:
                raise SystemExit(f"{path.name} differs from the verified source")
        else:
            path.write_text(content, encoding="utf-8", newline="\n")
    line_count = sum(isinstance(row, int) for page in pages for row in page)
    print(f"Verified {len(pages)} pages, {line_count} verse lines, and 6236 verses")


if __name__ == "__main__":
    main()
