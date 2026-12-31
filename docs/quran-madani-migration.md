# Fixed Madani Quran layout

All 604 pages use the Old Madinah line breaks. The opening pages have eight rows each. The rest have 15 rows, including surah headings and standalone Bismillahs. A heading can occupy the last row of the previous page. Ayah medallions occupy a token of their own so that they can appear at the beginning of a row when the print does.

Each ayah row is shaped as a complete Arabic line in [DigitalKhatt Old Madina](https://github.com/DigitalKhatt/digitalkhatt-js/blob/94b9f97d16fb23a25aa26b4c6395f0494f79f3c8/apps/site-angular/src/assets/fonts/hb/oldmadina.otf), bundled unchanged with its SIL Open Font License. The reader uses the font's own Unicode encoding for vowels, recitation marks and ayah medallions. Bismillah uses the font's calligraphic OpenType forms. Full-width verse rows use the font's justification and elongation alternates when they bring the line closer to the available width. The target width reserves 1.25% on each side for overhanging strokes, and text can draw into the margin. Horizontal expansion is capped at 4% so short lines such as the opening row on page 312 retain natural letter proportions. The reader measures RTL advances with the bundled typeface and distributes spare width across the space characters of regular rows. Compose uses a single text layout for drawing and long presses. Each page has its own graphics layer. The pager keeps adjacent pages ready, saves the settled page, and waits until the swipe animation finishes before preparing the next neighbor. Only rows marked as centered by the source keep their natural margins. Verse annotations move with the text, including search focus, playback highlights, notes and long-press selection.

[Quran for Android's image generator](https://github.com/quran/quran.com-images) uses earlier King Fahd Complex page fonts. Its page 312 font reports copyright reserved and has no embedded redistribution grant. DigitalKhatt provides a separately licensed rendition of Old Madinah calligraphy for our reader.

Surah headings use the classic Madani Surah Name V1 calligraphy. A narrow, full-width band places a mirrored ornament from the King Fahd Complex’s large Hafs Madinah Mushaf at each end. Title glyphs keep their proportions and remain accessible by their Arabic names. See the bundled `madani-header-art-NOTICE.txt` for source credits.

## Layout source and verification

`app/src/main/assets/quran/madani-lines.json` and `madani-display.txt` come from [DigitalKhatt Old Madinah](https://github.com/DigitalKhatt/digitalkhatt-js/blob/94b9f97d16fb23a25aa26b4c6395f0494f79f3c8/apps/site-angular/src/app/services/quran_text_old_madinah.ts) and its line-width table. The DigitalKhatt MIT notice is bundled beside them. Tanzil still supplies the search corpus and verse IDs. Search previews use the separate KFGQPC text and font.

The layout stores one array per page. Each integer counts the glyph tokens in a row, including ayah medallions and standalone recitation signs. A negative count centers the row. Strings prefixed with `s` contain a surah heading, and `b` identifies a standalone Bismillah.

Run the extractor in check mode against DigitalKhatt commit `94b9f97d16fb23a25aa26b4c6395f0494f79f3c8`:

```powershell
python scripts/Extract-MadaniLines.py <digitalkhatt-js-checkout> --check
```

The check compares the consonants of each display verse with the existing KFGQPC text and verifies the verse markers, page ranges, heading counts and Bismillah counts. It preserves the display source's line breaks, with its own spacing and mark encoding.
