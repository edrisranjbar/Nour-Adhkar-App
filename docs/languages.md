# App languages

General settings and onboarding offer فارسی / دری / کوردی / اردو / English / العربية. Farsi remains the default, independently of the device language. The `app_language` preference persists the selection, and a StateFlow updates the interface immediately. English uses LTR with Latin digits. The other interfaces remain RTL. A locale-specific context also localizes Android dialogs and resource strings without changing prayer calculations, saved method identifiers, timezone IDs, or reminder schedules.

The shared presentation components localize existing interface labels through the offline Arabic catalog. Formatted strings match complete templates with explicit placeholders; model IDs and stored values are not translated. Arabic mode uses Arabic digits and Arabic timezone labels. Article content has explicit Arabic variants with the same IDs. Custom entered content remains stored unchanged.

Persian translations are hidden in Arabic-mode adhkar cards, favorites, search previews, Quran cards, reminder bodies and shared adhkar. Original Arabic religious text is retained. Switching back to Persian restores the translations. Bibliographic source metadata is localized separately from religious text. Search in Arabic mode searches Arabic text only. Notifications and widgets use the persisted preference.

## Dari (Afghanistan)

Dari (`prs`, Android locale `fa-AF`) shares the Persian interface text, Persian digits, and the Persian adhkar meanings, Quran translations and tafsirs. `DariCatalog` changes only what differs in Afghan written use:

- **Solar months:** حمل، ثور، جوزا، سرطان، اسد، سنبله، میزان، عقرب، قوس، جدی، دلو، حوت. These are the same solar months, so dates and calculations do not change. تیر، مهر and دی are also ordinary words. They are replaced only as a whole label or beside a number (e.g. «۵ مهر ۱۴۰۵» becomes «۵ میزان ۱۴۰۵»), so «مهر» meaning kindness is left alone.
- **Gregorian months:** جنوری، فبروری، مارچ، اپریل، می، جون، جولای، اگست، سپتمبر، اکتوبر، نومبر، دسمبر. These are replaced only when the whole text is the month name, because «مه» is also a word.
- **Wording:** «گوشی» becomes «موبایل», including with suffixes such as «گوشی‌تان».

Replacements match whole words only and are idempotent, so text localized twice stays correct. Weekday and Hijri month names are the same in Dari. The regexes use explicit Arabic-script/Latin letter ranges instead of `\pL`. Android ICU rejected `\pL`, so choosing Dari crashed on the device, even though desktop JVM tests passed. A test now blocks Unicode property syntax in `DariCatalog`. Text that bypasses `AppLanguage.text()` shows the shared Persian wording.

## Kurdish (Sorani)

Kurdish (`ckb`, Android locale `ckb-IR`) is Central Kurdish (Sorani) in Arabic script, as read in Iranian and Iraqi Kurdistan. Like Urdu, it is a separate language with its own complete catalog, `KurdishCatalog`, keyed by the same Persian source text and run on the shared `PhraseCatalog` engine. `KurdishCatalogTest` fails if any Arabic catalog key is missing or a template loses a placeholder.

- **Digits:** Persian digits (U+06F0…), as written in Iranian Kurdistan.
- **Months:** a standalone solar month label uses its Kurdish name (خاکەلێوە، گوڵان، جۆزەردان … ڕەشەمە); dates and calculations do not change. Month names inside a formatted date are converted too: solar, Hijri and Gregorian («۵ مهر ۱۴۰۵» becomes «۵ ڕەزبەر ۱۴۰۵»). As in Dari, the ordinary words «مهر», «تیر», «دی», «مه», «صفر» and «رجب» are replaced only beside a number, so «مهر» meaning kindness is left alone. The patterns use plain letter ranges, not Unicode property classes.
- **Adhkar meanings:** adhkar show the original Arabic without the Persian meaning, as in Urdu and Arabic mode. No Kurdish adhkar meanings are bundled, and religious text is not machine-translated.
- **Citations:** short citations (`صحیح مسلم، حدیث ۷۱۳`, `سوره بقره، آیه ۲۸۶`) use Sorani spelling. Longer Persian notes about a dhikr's virtue stay in Persian rather than being partly converted.
- **Quran:** Muhammad Saleh Bamoki's Sorani translation from QuranEnc (`ckb_bamoki`; see `docs/quran.md`). Tafsir options are the Arabic tafsirs.
- **Dates:** like Urdu, the khatm deadline, sync time and tasbih history use the device's Gregorian format; the calendar screen still shows the Jalali calendar first.
- **Widget picker:** `values-b+ckb` gives the prayer widget's name and description in Kurdish when the device itself is in Kurdish.
- **Review:** the interface text was written without a native-speaker review. Have a Sorani speaker check it before treating it as final.

## Urdu (Pakistan)

Urdu (`ur`, Android locale `ur-PK`) is a separate language, not a Persian variant. It has its own complete interface catalog, `UrduCatalog`. The catalog is keyed by the same Persian source text as `ArabicCatalog`, and both run on the shared `PhraseCatalog` engine (literal phrases plus `{0}`/`{1}` templates, which Urdu reorders where its word order needs). `UrduCatalogTest` fails if any Arabic catalog key lacks an Urdu entry, so new interface text needs an Urdu line. Urdu uses the extended Arabic-Indic digits (U+06F0…) that it shares with Persian. The UI font (Vazirmatn) covers every Urdu letter (ٹ ڈ ڑ ں ھ ہ ے ۓ). It is a Naskh face; a Nastaliq font is a possible follow-up.

- **Hard-coded labels:** labels that used to be written as `if (arabic) "…" else "…"` (Quran reader, khatm plan, spotlight search, sync card, prayer widget) now use `pick(arabic, persian)`. `pick` localizes the Persian source through `AppLanguage.text()`, so Urdu (and Dari) reach them. Persian is unchanged.
- **Adhkar meanings:** adhkar show the original Arabic without the Persian meaning, as in Arabic mode. No Urdu adhkar meanings are bundled yet, and religious text is not machine-translated. Source citations use an Urdu spelling table (سورہ، آیت، بقرہ …).
- **Quran:** the Urdu translation is Muhammad Ibrahim Junagarhi's, from QuranEnc (`ur_junagarhi`; see `docs/quran.md`). Tafsir options are the Arabic tafsirs, because no Urdu tafsir is bundled.
- **Dates:** the khatm deadline, the sync time and the tasbih history use the device's Gregorian format for Urdu, as for Arabic. The calendar screen still shows the Jalali calendar first.
- **Not yet in Urdu:** articles (they have explicit Arabic versions only, so Urdu shows the Persian article) and text that bypasses `AppLanguage.text()`.

Tests: `AppLanguageTest` verifies formatted text, digit conversion, default fallback, and sharing without Persian translation. Verify changing language, opening collections, and reopening the app on a device before claiming installed behavior.

Android crash fix: escape both literal braces in the placeholder regexes. Android's ICU regex parser rejects the unescaped closing brace even though desktop JVM tests accepted it. The release was rebuilt and installed as a data-preserving update; switching from Persian to Arabic in Settings and a force-stop/relaunch with Arabic saved both succeeded on the connected Xiaomi 23129RAA4G. The Arabic home screen, including formatted countdown text, rendered successfully and the relaunched process had no crash-buffer entries. Release lint was skipped using the documented local-build flags.

## English

Choose English during setup or under Settings → General → App language. The saved code is `en`.
`EnglishCatalog` covers the shared offline phrase keys plus additional account, checklist and reciter labels.
Preserve positional placeholders when adding a phrase. Arabic recitations stay in Arabic, with RTL
typesetting on the Quran page. English readers get the Rowwad translation and Arabic tafsir options.
The app requests `/api/app-articles?locale=en` and stores this feed independently of the Persian cache.
Only published English articles appear. Deploy the corresponding website API before shipping the app.

### English duas and adhkar

EnglishAdhkar.kt pairs each original Arabic recitation with a short editorial name and an English rendering of its meaning. Repeated item IDs are local to collections, so the built-in lookup uses the Arabic text. The published collection lookup also checks the server item ID to distinguish uses of the same words. Keep the Arabic key identical to the content and add the source note to englishDhikrSources. Add published collection names and descriptions to EnglishCatalog. New or revised server texts need matching translations before rollout. Unknown texts stay in Arabic without borrowing another item's meaning.

Search indexes names and meanings alongside Arabic in English mode. The counter, favorites, shared text and cards, daily dhikr notification and preset tasbih phrases use the selected language. Custom tasbih phrases remain as entered.

Badge summaries, remaining goals, progress and share captions use AchievementLabels.kt. Keep English singular and plural units in sync with the three badge types.
