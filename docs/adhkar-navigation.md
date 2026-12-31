# Adhkar collection navigation

Home search keeps the search field and dashboard mounted while typing. A panel opens and animates beneath the field, with up to five suggestions. It searches built-in and admin-published collection titles, their localized names, Arabic dhikr text, and Persian translations in languages that show them. Collection titles rank ahead of text matches. Arabic and Persian letter variants such as «ك/ک» and «ي/ی», diacritics, and spacing variants are matched by the index. Selecting a result opens its collection and dismisses the keyboard. Clearing the query closes the panel.

System Back first dismisses the active drawer/dialog or returns from a nested screen/collection using its existing navigation. On Home, the first Back press shows «برای خروج دوباره بزنید»; another press within two seconds finishes `MainActivity`. The exit action is supplied by the activity directly rather than casting the localized `ContextThemeWrapper` to an activity. The confirmation resets when changing tabs, entering/leaving a collection or opening/closing the drawer; an expired confirmation starts a fresh two-press sequence. The first press always prompts, including immediately after device startup. The prompt follows the selected app language.

Home has a customizable «دسترسی سریع» section immediately before «فعالیت ۳۰ روز گذشته», after the daily checklist. Its themed icon cards open existing pages or individual dhikr collections; collection Back retains Home, and Quran-audio Back returns to Home. Initially Quran audio, tasbih, calendar, and post-prayer adhkar are selected. «ویرایش» opens a searchable, grouped checkbox sheet: changes remain a draft until «ذخیره», and Cancel/dismiss discards them. Removing every shortcut leaves an illustrated add-shortcut prompt so the section can always be configured again. Quick-access cards use three equal-width columns on phones and larger screens, with compact icons and padding. Labels wrap and cards grow vertically for larger text without clipping.

Selections are stored locally as an ordered JSON list of stable destination IDs in `nour_adhkar_prefs.home_shortcuts`, exposed through `PreferenceRepository` and `AdhkarViewModel`. Unknown/duplicate IDs are removed without restoring a user's intentionally empty selection; malformed saved data falls back to defaults. This display preference is excluded from account progress sync, and unrelated Home sections and bottom navigation retain their existing behavior.

Quran prayers (`quran_prayers`) and Sunnah prayers (`sunnah_prayers`) with a target count of one omit the circular repetition counter and any reading-action/status footer. Tapping the card retains its existing completion color/border feedback. Undo, saved progress, next-incomplete navigation and collection completion retain their existing behavior. Other collections and any multi-repeat items retain the circular counter.

The Home section «اذکار و دعاها» has a «بیشتر» action that opens the separate اذکار و ادعیه (`adhkar`) collection page, which uses the existing category tiles and selection behavior. Morning, evening, sleep, daily, Quran prayers, and Sunnah prayers remain on Home and are excluded from this grid. Sleep and daily adhkar appear side by side beneath morning and evening, using the same compact icon-only cards as Quran prayers and Sunnah prayers. All other categories and the existing counter shortcut move from Home to this page. Streak, prayer times, emotional verse, checklist and activity sections are unchanged. Opening a collection does not change the active tab, so leaving it returns to the collections page.

Two collections were added at user request:

- **«دعای پس از اذان» (`after_adhan`, 3 items):** the reply to the muezzin at «حَيَّ عَلَى الصَّلَاةِ/الْفَلَاحِ» (Sahih Muslim 385), the testimony said on hearing the muezzin (Muslim 386), and the dua of al-wasila after the adhan (Sahih al-Bukhari 614).
- **«دعای نماز جنازه» (`funeral_prayer`, 2 items):** «اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ…» (Sahih Muslim 963) and «اللَّهُمَّ اغْفِرْ لِحَيِّنَا وَمَيِّتِنَا…» (Abu Dawud 3201, graded sahih by al-Albani; Tirmidhi 1024).

The Arabic text and numbers were checked against the canonical collections (standard numbering; text from the fawazahmed0/hadith-api dataset) on 2026-10-09. The Muslim 963 text keeps the narration's «أَوْ مِنْ عَذَابِ النَّارِ». The salawat-after-adhan hadith was left out because its reference could not be verified the same way. Both collections appear on this page and in quick-access shortcuts. Home search results now open the collection they came from (looked up from `AdhkarData.categories`); previously only six titles were mapped and others opened the morning adhkar.

The app-sharing action is available in «درباره برنامه» rather than the navigation drawer.

### After-adhan text audit (2026-10-29)

Reviewed all three built-in `after_adhan` Arabic texts and their Persian translations against [Sahih Muslim 385](https://sunnah.com/muslim:385), [Sahih Muslim 386](https://sunnah.com/muslim:386), and [Sahih al-Bukhari 614](https://sunnah.com/bukhari:614). No spelling error or substantive translation error was found; the content was retained. Muslim 386 explicitly records the variant beginning «وَأَنَا أَشْهَدُ», so this opening is intentional. The imperative «آتِ» in the third item is correct. Its translation preserves al-wasilah as a named rank; [Sahih Muslim 384](https://sunnah.com/muslim:384) explains that it is a rank in Paradise. The Persian wording about raising the Prophet to the promised praised station conveys the Arabic meaning. The live `/api/app-adhkar` response had no after-adhan collection at the time of this audit, so no admin-supplied entry needed a separate correction. This review did not build or install the app.

The daily checklist home-screen widget shows today's tasks and progress. Tapping a task's row, status icon, or title toggles its completion for the current day, refreshes the list and progress, and uses the same saved checklist state as the in-app screen. The widget header and footer open the full checklist.

The achievements destination is opened from the trophy icon beside the favorites heart in the Home app bar, or from the banner on the signed-in Profile screen (not from the drawer). Its back button returns to wherever it was opened from. It derives three awards from existing local data: active days, completed daily-checklist tasks, and saved tasbih counts. An emerald summary hero shows unlocked levels out of the total and the closest next goal; below it, the two-column gallery shows all three awards with illustrated artwork, shield-shaped level badges, progress bars, and locked/unlocked milestones. Its centered app bar has a back button on the right and no information action. Tapping an award opens a full-screen visual detail page with a full-bleed hero, overlapping emblem, recent activity, current progress, and all three thresholds. The first visit establishes the current levels as a baseline; later level increases open a full-screen celebration with an explicit share action and Continue button. No account or network connection is required.

## First-run onboarding

New installations open a five-step, swipeable onboarding (the last step is an optional sign-in, see docs/account.md) before the main drawer UI. The flow introduces the primary offline features, lets the user select Persian or Arabic, offers daily-reminder and light/dark appearance choices, and ends with a localized summary. The stepper, back/continue controls, and horizontal gestures stay synchronized. Completing the final step persists the choice; notification permission is requested only when the user has kept daily reminders enabled. Prayer settings, location access, user content, and progress are not changed by onboarding.


The navigation drawer starts with a Telegram-style profile header (avatar, name/email, streak count) that opens Profile. It no longer lists Home, Quran, tasbih, daily checklist, Settings, achievements, Profile, messages, or the progress heart. Favorites opens from the drawer and the daily heart appears beside notifications on Home.

The drawer lists «اذکار و ادعیه», «تقویم», «قرآن صوتی», «قبله‌نما», «علما و مشاهیر», «مقالات», «قضای روزه», «حمایت مالی» and «درباره برنامه». «تقویم» opens the Jalali/Hijri month calendar with occasions and activity (see [docs/calendar.md](calendar.md)); «قرآن صوتی» opens the dedicated Qari/Surah listening player (see [docs/quran.md](quran.md)); «قضای روزه» opens the missed-fast tracker (see [docs/qaza-tracker.md](qaza-tracker.md)). The bottom navigation keeps its five destinations and highlights Quran while the listening screen is open.

Android Back from «قرآن صوتی» returns to the page it was opened from, including the Quran reader when opened from its reciter menu.

## Verses for a feeling

Home's «امروز دلت چه حالی دارد؟» card has six feelings, each with 10 verses in `AdhkarData.emotionalAyat` (Arabic from the bundled Tanzil Uthmani text, Persian from Tanzil `fa.khorramdel`, the complete Khorramdel translation; the card shows the verse and its reference, with the translation in Persian and Dari). `PreferenceRepository.pickFeelingAyahId` keeps the same verse for a feeling all day, picks an unseen one on each new day, and starts a new round only after all 10 have been shown, so the same verse does not repeat for a feeling. The approved selection, source integrity rules and context notes are documented in [emotional-ayat.md](emotional-ayat.md).

The built-in morning collection includes «أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ» with the meaning «از خدا آمرزش می‌خواهم و به سوی او توبه می‌کنم.» Hisn al-Muslim gives its count as 100 times **during the day**, rather than 100 times exclusively in the morning. Sources: [Hisn al-Muslim 96](https://sunnah.com/hisn:96), [Sahih al-Bukhari 6307](https://sunnah.com/bukhari:6307), and [Sahih Muslim 2702](https://sunnah.com/muslim:2702).

The morning collection also includes the Qur'anic phrase «حَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ ۖ عَلَيْهِ تَوَكَّلْتُ ۖ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ» (At-Tawbah 9:129), with the reported count of seven in the morning and evening. Sunan Abi Dawud 5081 records this as a statement of Abu al-Darda', and scholars differed over its grading; the app labels that source status instead of presenting it as an undisputed prophetic report. See [the hadith text and grading comparison](https://sunnah.com/abudawud:5081) and [Abu Dawud 5081 commentary and variant gradings](https://mohaddis.com/View/Abu-Daud/T2/5081).

## Audio playback safety

Adhkar playback controls wait until MediaPlayer is prepared. Cancelled downloads cannot start playback or overwrite a newer session; preparation errors remain recoverable and stale player callbacks are ignored.

Audio notifications use the legacy notification builder on Android 7/API 24–25 and notification channels from API 26 onward. Foreground location requests handle permission revocation during acquisition and return the existing recovery message; no background location is requested.

Release bundles include all language resources (language splitting is disabled), so switching Persian/Arabic works offline after installation from an AAB.

## اذکار پس از نماز (`after_salah`)

Six items in order: استغفار ×۳ and «اللهم أنت السلام» (Muslim 591), then تسبیح ×۳۳، تحمید ×۳۳، تکبیر ×۳۳ (Muslim 595, Bukhari 843) and the completion line «لا إله إلا الله وحده…» ×۱ (Muslim 597). This is the Sunni narration only; the Fatimah tasbih (34/33/33) and extras (Ayat al-Kursi, al-Mu'awwidhat) are not included yet. Wording, counts and hadith numbers still need review by a knowledgeable reviewer before release.

The Home card «فعالیت ۳۰ روز گذشته» has an «آمار» button that opens «آمار من», with two summary cards and one activity chart for 7-day, 30-day or 12-month ranges (see [docs/stats.md](stats.md)). Back returns to Home. The bottom navigation and drawer are unchanged.
# Daily morning and evening counters

Shared dua/dhikr images omit the source/reference caption. The source remains available in the reading screen and text-sharing format.

In the adhkar counter screen, counting plays the count sound when sound is enabled. A 100 ms vibration occurs when starting the transition to the next incomplete dhikr, when vibration is enabled. It does not wait for the scroll animation to finish, so cancelling that animation cannot skip the feedback. Finishing the final dhikr does not vibrate because there is no next item. Tasbih feedback keeps its existing behavior.

Morning and evening dhikr counts apply to the device's current local calendar day. Counts last updated on another day are displayed as zero, and a new increment starts at one. The display refreshes while the app remains open across midnight. Other collections keep their existing counter behavior.
