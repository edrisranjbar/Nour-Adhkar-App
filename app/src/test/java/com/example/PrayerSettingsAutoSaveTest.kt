package com.example

import com.example.prayer.PrayerSettings
import com.example.prayer.prayerSettingsForAutoSave
import org.junit.Assert.*
import org.junit.Test

class PrayerSettingsAutoSaveTest {
    private val saved = PrayerSettings("تهران", 35.6892, 51.3890, automaticLocation = false)

    @Test fun savesSelectedLocationAndAllCalculationFields() {
        val draft = saved.copy(location = "شیراز", latitude = 29.59, longitude = 52.58,
            zone = "UTC", method = "KARACHI", hanafi = true, offsets = listOf(1, 2, 3, 4, 5, 6))
        assertEquals(draft, prayerSettingsForAutoSave(saved, draft, true, false))
    }

    @Test fun incompleteSearchPreservesLocationButSavesIndependentSettings() {
        val draft = saved.copy(location = "ش", latitude = Double.NaN, longitude = Double.NaN,
            automaticLocation = true, method = "KARACHI", hanafi = true, zone = "UTC", offsets = List(6) { 2 })
        assertEquals(saved.copy(method = "KARACHI", hanafi = true, zone = "UTC", offsets = List(6) { 2 }),
            prayerSettingsForAutoSave(saved, draft, false, false))
    }

    @Test fun firstSelectedLocationSavesWithoutAnExplicitAdd() {
        assertEquals(saved, prayerSettingsForAutoSave(PrayerSettings(), saved, true, false))
        assertNull(prayerSettingsForAutoSave(PrayerSettings(), saved, false, false))
    }

    @Test fun newAdditionalPlaceRemainsAnExplicitCreationAction() {
        assertNull(prayerSettingsForAutoSave(saved, saved.copy(location = "شیراز"), true, true))
    }

    @Test fun skipsInvalidOrUnchangedSettingsAndSavesCorrectionReset() {
        assertNull(prayerSettingsForAutoSave(saved, saved, true, false))
        assertNull(prayerSettingsForAutoSave(saved, saved.copy(zone = "invalid"), true, false))
        assertNull(prayerSettingsForAutoSave(saved, saved.copy(latitude = Double.NaN), true, false))
        assertNull(prayerSettingsForAutoSave(saved, saved.copy(offsets = List(6) { 31 }), true, false))
        assertEquals(saved, prayerSettingsForAutoSave(saved.copy(offsets = List(6) { 5 }), saved, true, false))
    }
}
