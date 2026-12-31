# Home event countdown

The card appears after prayer times. GET /api/event-countdown returns server time and enabled schedules in epoch milliseconds, ordered by target. The nearest active event wins. Settings are cached for offline use and refreshed on resume and every minute on Home. Disabling takes effect after a successful refresh. Each greeting plays once per event and target on this installation within the configured grace period.

Deploy the Laravel migration, routes, controller and panel views with public storage linked. Configure /admin/settings/countdown using Tehran local time. Images are optional per theme. Keep artwork on the left. The bundled crescent and mosque are the default. Both debug and release builds hide the card until a valid server schedule is available.

## Localized messages

Persian uses the original label suffix and greeting. The feed adds a translations object keyed by prs, ar, ckb, ur and en. Each entry contains a label with exactly one literal {time} and a greeting. The app formats the remaining time locally and uses the selected language on each render. Older cached Ramadan schedules use built-in translations. Other events without a translation retain the Persian copy.

In the panel, use the Ramadan button to fill blank fields, then review the preview and greeting for each language before saving. Keep text out of shared artwork. The schedule and one-time greeting state are shared across languages. These messages do not control reminder notifications.
