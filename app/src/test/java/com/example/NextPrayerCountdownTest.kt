package com.example

import com.example.prayer.AdhanPrayer
import com.example.prayer.PrayerSettings
import com.example.prayer.nextAdhanTime
import com.example.prayer.nextPrayerCountdown
import org.junit.Assert.*
import org.junit.Test
import java.util.Date

class NextPrayerCountdownTest {
    private val settings = PrayerSettings("تهران", 35.6892, 51.3890)
    private val noon = 1795521600000L

    @Test fun invalidLocationHasNoInventedCountdown() {
        assertNull(nextPrayerCountdown(PrayerSettings(), noon))
    }

    @Test fun sunriseIsNeverACountdownTarget() {
        val sunrise = settings.times(Date(noon))[1].second!!.time
        val next = nextPrayerCountdown(settings, sunrise - 60_000)!!
        assertEquals(AdhanPrayer.DHUHR, next.first)
        assertTrue(next.second > sunrise)
    }

    @Test fun atPrayerBoundaryMovesToFollowingPrayer() {
        val dhuhr = settings.times(Date(noon))[2].second!!.time / 1000 * 1000
        assertEquals(AdhanPrayer.ASR, nextPrayerCountdown(settings, dhuhr)!!.first)
    }

    @Test fun afterIshaUsesNextLocalDaysFajrEvenWhenDeviceTimezoneDiffers() {
        val selected = settings.copy(zone = "Pacific/Auckland", latitude = -36.8485, longitude = 174.7633)
        val isha = selected.times(Date(noon))[5].second!!.time
        val next = nextPrayerCountdown(selected, isha + 1000)!!
        assertEquals(AdhanPrayer.FAJR, next.first)
        assertEquals(nextAdhanTime(selected, AdhanPrayer.FAJR, isha + 1000), next.second)
        assertTrue(next.second > isha)
    }

    @Test fun savedMinuteCorrectionsAreAppliedToCountdown() {
        val base = settings.times(Date(noon))[2].second!!.time / 1000 * 1000
        val adjusted = settings.copy(offsets = listOf(0, 0, 10, 0, 0, 0))
        assertEquals(base + 10 * 60_000, nextPrayerCountdown(adjusted, base - 60_000)!!.second)
    }
}
