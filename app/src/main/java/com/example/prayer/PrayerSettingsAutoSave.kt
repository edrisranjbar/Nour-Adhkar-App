package com.example.prayer

internal fun prayerSettingsForAutoSave(
    saved: PrayerSettings,
    draft: PrayerSettings,
    locationSelected: Boolean,
    addingNewPlace: Boolean
): PrayerSettings? {
    if (addingNewPlace) return null
    val candidate = if (locationSelected) draft else saved.copy(
        zone = draft.zone,
        method = draft.method,
        hanafi = draft.hanafi,
        offsets = draft.offsets
    )
    return candidate.takeIf { it.isValid() && it != saved }
}
