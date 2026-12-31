# Personal checklist tasks

Users can add, edit and delete personal tasks with a title (200 characters), notes (5000 characters), and no/daily/weekly/monthly recurrence. Tasks remain visible until deleted. One-off completion persists; recurring completion applies to the current recurrence period. Weekly periods run seven days from creation; monthly periods use the creation day, clamping to the last day of shorter months. Editing recurrence clears the current completion marker. Existing built-in checklist items retain their daily completion storage.

Task definitions and completion markers are persisted locally under one `checklist_task_<UUID>` preference per task. The existing authenticated progress sync uploads each as an independent last-write-wins record to the account's `app_progress_backups.records` database column. Deleted tasks retain a tombstone so another device cannot silently recreate them. Offline and signed-out edits remain local until account sync succeeds. The backend must deploy its expanded progress-record validation before clients can sync these keys. No new public endpoint is required.

Personal tasks appear in the checklist widget and can be completed there. Returning to the app reloads widget changes. The task editor supports description, recurrence, editing and deletion; it does not schedule notification reminders.

Calendar recurrence uses Android's built-in Calendar APIs, including on API 24–25, without a desugaring runtime dependency.
