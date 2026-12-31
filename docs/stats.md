# Statistics (آمار من)

The «آمار» button on the Home card «فعالیت ۳۰ روز گذشته» opens «آمار من». It's fully offline and stores nothing new.

## Screen

The page is deliberately compact: exactly two summary cards followed by one activity chart panel.

- **Summary cards:** current streak (the same value as Home) and active days this Jalali month. Large counts, themed filled surfaces and icon badges give the two cards distinct emphasis. Cards grow with text and stay equal-height within their row.
- **One chart:** «فعالیت شما» defaults to seven days of tasbih. Range chips switch between ۷ روز, ۳۰ روز, and ۱۲ ماه within this same panel. A compact metric menu switches between tasbih, checklist completions and active days.
- The large number is the selected metric's total over the displayed range. Daily active-day bars are 0 or 1; monthly bars count active days within that month. The selected date/month and its value appear in a small footer; tapping a bar changes that selection.
- Time remains chronological, older on the left and newer on the right, independently of RTL labels. Monthly labels avoid crowding the selected month; edge labels are clamped within the chart bounds.
- With no history, the same chart displays zero bars and one brief inline prompt. Activity is shown from the first recorded day rather than hidden until three active days exist. There are no sample values, stacked daily/monthly/lifetime chart cards, or separate empty-state card.

Surfaces, accents and the subtle chart-panel gradient use Material theme roles for light and dark mode. Text uses the current font scale and localized labels; values use Persian digits. The existing chart animation honors the system's remove-animations setting, and its TalkBack description includes the range, metric, total and selected point. The loading indicator remains while local statistics are fetched.

## Data

- **Source:** `stats/StatsAggregator.kt` (pure, unit-tested) works on Julian Day Numbers from:
  - **Tasbih sessions:** all of them, from `TasbihSessionDao.getAllSessions`. The live flow is capped at 500, so it's not used.
  - **Checklist:** completed items for every stored day, via `PreferenceRepository.getAllChecklistCompletionCounts`.
  - **Active days:** the same rule as the streak: activity day keys, any tasbih session, or dhikr progress.
- **Loading:** `AdhkarViewModel.refreshStats()` builds the input on `Dispatchers.Default` when the page opens.
- **Not included yet:** per-day counts for morning, evening and other adhkar collections. The app keeps only each dhikr's current count, not a history. Including them needs a small daily log, which would fill only from the day it ships.

Charts are hand-drawn on a Compose `Canvas` (`ui/components/StatsCharts.kt`). That means no chart dependency, full control over right-to-left layout and digits, and it stays fast with hundreds of points.
