package com.example.prayer

/** Same offline calculations and saved timezone as the adhan alarms; never includes sunrise. */
fun nextPrayerCountdown(settings: PrayerSettings, now: Long): Pair<AdhanPrayer, Long>? =
    AdhanPrayer.entries.mapNotNull { prayer ->
        nextAdhanTime(settings, prayer, now)?.let { prayer to it }
    }.minByOrNull { it.second }
