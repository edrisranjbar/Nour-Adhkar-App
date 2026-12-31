package com.example.data.repository

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONObject
import java.util.Calendar

class PreferenceRepository(context: Context) {
    private val appContext = context.applicationContext

    fun isOnboardingComplete(): Boolean = prefs.getBoolean("onboarding_complete", false)

    fun setOnboardingComplete(completed: Boolean) {
        prefs.edit().putBoolean("onboarding_complete", completed).apply()
    }

    fun getAppLanguage() = com.example.ui.language.AppLanguage.fromCode(prefs.getString("app_language", "fa"))

    fun setAppLanguage(language: com.example.ui.language.AppLanguage) {
        prefs.edit().putString("app_language", language.code).apply()
        com.example.widget.PrayerTimesWidgetProvider.updateAll(appContext)
    }

    private val prefs: SharedPreferences = context.getSharedPreferences(
        "nour_adhkar_prefs",
        Context.MODE_PRIVATE
    )

    fun getHomeShortcuts(): List<String> {
        val saved = prefs.getString("home_shortcuts", null) ?: return com.example.data.model.HomeShortcuts.defaults
        return runCatching {
            val array = org.json.JSONArray(saved)
            com.example.data.model.HomeShortcuts.normalize((0 until array.length()).map { array.getString(it) })
        }.getOrDefault(com.example.data.model.HomeShortcuts.defaults)
    }

    fun setHomeShortcuts(ids: List<String>) {
        val valid = com.example.data.model.HomeShortcuts.normalize(ids)
        prefs.edit().putString("home_shortcuts", org.json.JSONArray(valid).toString()).apply()
    }

    fun getPrayerSettings(): com.example.prayer.PrayerSettings = runCatching {
        com.example.prayer.PrayerSettings(prefs.getString("prayer_location", "").orEmpty(),
            prefs.getString("prayer_lat", "0")!!.toDouble(), prefs.getString("prayer_lon", "0")!!.toDouble(),
            prefs.getString("prayer_zone", "Asia/Tehran")!!, prefs.getString("prayer_method", "MUSLIM_WORLD_LEAGUE")!!,
            prefs.getBoolean("prayer_hanafi", false),
            prefs.getBoolean("prayer_automatic_location", prefs.getString("prayer_location", "").orEmpty() in listOf("", "موقعیت فعلی")),
            prefs.getString("prayer_offsets", null)?.split(',')?.map { it.toInt() }
                ?.takeIf { it.size == 6 && it.all { m -> m in -com.example.prayer.MAX_OFFSET_MINUTES..com.example.prayer.MAX_OFFSET_MINUTES } }
                ?: List(6) { 0 })
    }.getOrDefault(com.example.prayer.PrayerSettings())
    /**
     * Saved prayer places. The legacy prayer_* keys above always mirror the active place, so the
     * widget, adhan scheduler, reminders and Qibla keep reading [getPrayerSettings] unchanged.
     */
    fun getPrayerPlaces(): com.example.prayer.PrayerPlaces {
        com.example.prayer.PrayerPlaces.fromJson(prefs.getString("prayer_places", null), prefs.getString("prayer_active_place", null))
            ?.let { return it }
        val migrated = com.example.prayer.PrayerPlaces.migrate(getPrayerSettings()) { java.util.UUID.randomUUID().toString() }
        storePrayerPlaces(migrated)
        return migrated
    }

    /** Name of the active saved place (e.g. «خانه»), shown in the widget and adhan notification. */
    fun getActivePlaceName(): String? = getPrayerPlaces().active?.name?.takeIf { it.isNotBlank() }

    /** Persists [places] and mirrors the active place into the legacy keys. */
    fun setPrayerPlaces(places: com.example.prayer.PrayerPlaces) {
        storePrayerPlaces(places)
        places.active?.let { writePrayerSettings(it.settings) }
        com.example.widget.PrayerTimesWidgetProvider.updateAll(appContext)
    }

    private fun storePrayerPlaces(places: com.example.prayer.PrayerPlaces) {
        prefs.edit().putString("prayer_places", places.toJson()).putString("prayer_active_place", places.activeId).apply()
    }

    /** Saves edits to the active place (or creates the first place when there is none). */
    fun setPrayerSettings(value: com.example.prayer.PrayerSettings) {
        val places = getPrayerPlaces()
        val active = places.active
        storePrayerPlaces(
            if (active == null) places.add(com.example.prayer.PrayerPlace(java.util.UUID.randomUUID().toString(),
                value.location.takeUnless { it == "موقعیت فعلی" } ?: "مکان من", value))
            else places.update(active.copy(settings = value))
        )
        writePrayerSettings(value)
        com.example.widget.PrayerTimesWidgetProvider.updateAll(appContext)
    }

    private fun writePrayerSettings(value: com.example.prayer.PrayerSettings) {
        prefs.edit().putString("prayer_location", value.location).putString("prayer_lat", value.latitude.toString())
            .putString("prayer_lon", value.longitude.toString()).putString("prayer_zone", value.zone)
            .putString("prayer_method", value.method).putBoolean("prayer_hanafi", value.hanafi)
            .putBoolean("prayer_automatic_location", value.automaticLocation)
            .putString("prayer_offsets", value.offsets.joinToString(",")).apply()
    }

    fun getAdhanSound(): com.example.prayer.AdhanSound {
        // A missing choice uses the short call. An explicitly saved empty ID stays silent.
        val saved = com.example.prayer.AdhanSound(prefs.getString("adhan_sound_id", com.example.prayer.DEFAULT_ADHAN_SOUND_ID).orEmpty())
        return saved.takeIf { it.isSelected } ?: com.example.prayer.AdhanSound()
    }

    fun isPrayerCountdownEnabled(): Boolean = prefs.getBoolean("prayer_countdown_enabled", true)

    fun setPrayerCountdownEnabled(enabled: Boolean) {
        prefs.edit().putBoolean("prayer_countdown_enabled", enabled).apply()
    }

    /** Keep settings in sync even when the user dismisses the notification over the open app. */
    fun observePrayerCountdownEnabled(onChange: (Boolean) -> Unit): () -> Unit {
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            if (key == "prayer_countdown_enabled") onChange(isPrayerCountdownEnabled())
        }
        prefs.registerOnSharedPreferenceChangeListener(listener)
        return { prefs.unregisterOnSharedPreferenceChangeListener(listener) }
    }

    /** Adhan loudness as a share of the phone's alarm volume, 0.1 to 1 (default: full). */
    fun getAdhanVolume(): Float = prefs.getFloat("adhan_volume", 1f).coerceIn(0.1f, 1f)

    fun setAdhanVolume(volume: Float) {
        prefs.edit().putFloat("adhan_volume", volume.coerceIn(0.1f, 1f)).apply()
    }

    fun setAdhanSound(sound: com.example.prayer.AdhanSound) {
        require(sound.id.isEmpty() || sound.isSelected)
        prefs.edit().putString("adhan_sound_id", sound.id)
            .remove("adhan_sound_uri").remove("adhan_sound_name").apply()
    }

    fun getAdhanPrayers(): Set<com.example.prayer.AdhanPrayer> =
        prefs.getStringSet("adhan_prayers", emptySet()).orEmpty().mapNotNull { id ->
            com.example.prayer.AdhanPrayer.entries.firstOrNull { it.name == id }
        }.toSet()

    fun setAdhanPrayer(prayer: com.example.prayer.AdhanPrayer, enabled: Boolean) {
        val selected = getAdhanPrayers().toMutableSet()
        if (enabled) selected.add(prayer) else selected.remove(prayer)
        prefs.edit().putStringSet("adhan_prayers", selected.map { it.name }.toSet()).apply()
    }

    /** One global opt-in. An existing selection keeps the feature enabled for all five prayers. */
    fun getPostPrayerReminderPrayers(): Set<com.example.prayer.AdhanPrayer> {
        val saved = prefs.getStringSet("post_prayer_reminder_prayers", emptySet()).orEmpty()
        return if (com.example.prayer.AdhanPrayer.entries.any { it.name in saved })
            com.example.prayer.AdhanPrayer.entries.toSet() else emptySet()
    }

    fun setPostPrayerReminderEnabled(enabled: Boolean) {
        val selected = if (enabled) com.example.prayer.AdhanPrayer.entries.map { it.name }.toSet() else emptySet()
        prefs.edit().putStringSet("post_prayer_reminder_prayers", selected).apply()
    }

    fun isVibrationEnabled(): Boolean {
        return prefs.getBoolean("vibration_enabled", true)
    }

    fun setVibrationEnabled(enabled: Boolean) {
        prefs.edit().putBoolean("vibration_enabled", enabled).apply()
    }

    fun isSoundEnabled(): Boolean {
        return prefs.getBoolean("sound_enabled", true)
    }

    fun setSoundEnabled(enabled: Boolean) {
        prefs.edit().putBoolean("sound_enabled", enabled).apply()
    }

    fun getFontScale(): Float {
        return prefs.getFloat("font_scale", 1.0f)
    }

    fun setFontScale(scale: Float) {
        prefs.edit().putFloat("font_scale", scale).apply()
    }

    fun isDarkModeEnabled(): Boolean = prefs.getBoolean("dark_mode_enabled", false)

    fun setDarkModeEnabled(enabled: Boolean) {
        prefs.edit().putBoolean("dark_mode_enabled", enabled).apply()
        com.example.widget.PrayerTimesWidgetProvider.updateAll(appContext)
    }

    fun getQuranLastReadPage(): Int = prefs.getInt("quran_last_read_page", 1).coerceIn(1, 604)

    fun setQuranLastReadPage(page: Int) {
        prefs.edit().putInt("quran_last_read_page", page.coerceIn(1, 604)).apply()
    }

    fun getQuranReaderColor(): String = prefs.getString("quran_reader_color", "night").orEmpty()

    fun setQuranReaderColor(colorId: String) {
        prefs.edit().putString("quran_reader_color", colorId).apply()
    }

    /** Chosen Quran translation id for [languageCode]; null means that language's default. */
    fun getQuranTranslation(languageCode: String): String? = prefs.getString("quran_translation_$languageCode", null)

    fun setQuranTranslation(languageCode: String, translationId: String) {
        prefs.edit().putString("quran_translation_$languageCode", translationId).apply()
    }

    /** Chosen Quran tafsir id for [languageCode]; null means that language's default. */
    fun getQuranTafsir(languageCode: String): String? = prefs.getString("quran_tafsir_$languageCode", null)

    fun setQuranTafsir(languageCode: String, tafsirId: String) {
        prefs.edit().putString("quran_tafsir_$languageCode", tafsirId).apply()
    }

    fun getQuranHighlights(): Map<String, String> = getQuranMap("quran_highlights")

    fun setQuranHighlight(verseId: String, color: String?) {
        updateQuranMap("quran_highlights", verseId, color)
    }

    fun getQuranNotes(): Map<String, String> = getQuranMap("quran_notes")

    fun setQuranNote(verseId: String, note: String?) {
        updateQuranMap("quran_notes", verseId, note?.trim()?.takeIf { it.isNotEmpty() })
    }

    fun hasAchievementLevelBaseline(): Boolean = prefs.contains("achievement_levels_seen")

    fun getAchievementLevelsSeen(): Map<String, Int> = runCatching {
        val value = JSONObject(prefs.getString("achievement_levels_seen", "{}").orEmpty())
        buildMap {
            val keys = value.keys()
            while (keys.hasNext()) {
                val id = keys.next()
                put(id, value.optInt(id, 0))
            }
        }
    }.getOrDefault(emptyMap())

    fun setAchievementLevelsSeen(levels: Map<String, Int>) {
        prefs.edit().putString("achievement_levels_seen", JSONObject(levels as Map<*, *>).toString()).apply()
    }

    fun getCustomDhikr(): List<String> =
        prefs.getStringSet("custom_dhikr", emptySet()).orEmpty().sorted()

    fun addCustomDhikr(text: String): List<String> {
        val updated = getCustomDhikr().toMutableSet().apply { add(text.trim()) }
        prefs.edit().putStringSet("custom_dhikr", updated).apply()
        return updated.sorted()
    }

    fun removeCustomDhikr(text: String): List<String> {
        val updated = getCustomDhikr().toMutableSet().apply { remove(text) }
        prefs.edit().putStringSet("custom_dhikr", updated).apply()
        return updated.sorted()
    }

    fun getTasbihCounts(): Map<String, Int> = runCatching {
        val obj = JSONObject(prefs.getString("tasbih_counts_map", "{}").orEmpty())
        buildMap {
            val keys = obj.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                val count = obj.optInt(key, 0)
                if (count > 0) put(key, count)
            }
        }
    }.getOrDefault(emptyMap())

    fun setTasbihCount(dhikr: String, count: Int) {
        val updated = getTasbihCounts().toMutableMap().apply {
            if (count <= 0) remove(dhikr) else put(dhikr, count)
        }
        val serialized = JSONObject(updated as Map<*, *>).toString()
        prefs.edit().putString("tasbih_counts_map", serialized).apply()
    }

    fun clearTasbihCounts() {
        prefs.edit().remove("tasbih_counts_map").apply()
    }

    fun getSelectedTasbihDhikr(): String =
        prefs.getString("selected_tasbih_dhikr", "سبحان الله") ?: "سبحان الله"

    fun setSelectedTasbihDhikr(dhikr: String) {
        prefs.edit().putString("selected_tasbih_dhikr", dhikr).apply()
    }

    fun getFavoriteDhikrKeys(): Set<String> =
        prefs.getStringSet("favorite_dhikr_keys", emptySet())?.toSet().orEmpty()

    fun toggleFavoriteDhikr(key: String): Set<String> {
        val updated = getFavoriteDhikrKeys().toMutableSet().apply {
            if (!add(key)) remove(key)
        }
        prefs.edit().putStringSet("favorite_dhikr_keys", updated).apply()
        return updated.toSet()
    }

    /** Days added to the calculated Umm al-Qura Hijri date to match local moon sighting. */
    fun getHijriOffset(): Int = prefs.getInt("hijri_offset", 0)
        .coerceIn(-com.example.calendar.Hijri.MAX_OFFSET, com.example.calendar.Hijri.MAX_OFFSET)

    fun setHijriOffset(days: Int) {
        prefs.edit().putInt("hijri_offset", days.coerceIn(-com.example.calendar.Hijri.MAX_OFFSET, com.example.calendar.Hijri.MAX_OFFSET)).apply()
    }

    fun getActivityDayKeys(): Set<Long> =
        prefs.getStringSet("activity_day_keys", emptySet()).orEmpty().mapNotNull(String::toLongOrNull).toSet()

    // Separate from the worship streak, which includes non-dhikr activities.
    fun lastDhikrDay(): Long = prefs.getLong("last_dhikr_day", 0L)

    fun markDhikrToday(): Long {
        val today = currentDayKey()
        if (lastDhikrDay() != today) prefs.edit().putLong("last_dhikr_day", today).apply()
        return today
    }

    fun clearDhikrDay() = prefs.edit().remove("last_dhikr_day").apply()

    fun markActivityToday(): Set<Long> {
        val today = currentDayKey()
        val updated = getActivityDayKeys().toMutableSet().apply { add(today) }
        prefs.edit().putStringSet("activity_day_keys", updated.map(Long::toString).toSet()).apply()
        // Other real activity now backs the day, so unchecking checklist items must not clear it.
        setChecklistOnlyDays(getChecklistOnlyDays() - today)
        return updated
    }

    /** Days whose only activity mark came from the checklist, so unchecking everything can undo it. */
    private fun getChecklistOnlyDays(): Set<Long> =
        prefs.getStringSet("checklist_only_activity_days", emptySet()).orEmpty().mapNotNull(String::toLongOrNull).toSet()

    private fun setChecklistOnlyDays(days: Set<Long>) {
        prefs.edit().putStringSet("checklist_only_activity_days", days.map(Long::toString).toSet()).apply()
    }

    /**
     * Checks or unchecks a checklist item for [dayKey] and keeps today's streak activity in step.
     * The first checked item makes the day active; removing the last one takes that mark back unless
     * something else (a dhikr, a tasbih session, a made-up fast) also made the day active.
     * Shared by the app and the home-screen widget.
     */
    fun setChecklistItemWithActivity(dayKey: Long, itemId: String, completed: Boolean): Set<String> {
        val updated = setDailyChecklistItemCompleted(dayKey, itemId, completed)
        if (dayKey != currentDayKey()) return updated
        val today = dayKey
        val keys = getActivityDayKeys()
        if (completed) {
            if (today !in keys) {
                markActivityToday()
                setChecklistOnlyDays(getChecklistOnlyDays() + today)
            }
        } else if (updated.isEmpty() && today in getChecklistOnlyDays()) {
            prefs.edit().putStringSet("activity_day_keys", (keys - today).map(Long::toString).toSet()).apply()
            setChecklistOnlyDays(getChecklistOnlyDays() - today)
        }
        return updated
    }

    fun getSelectedFeeling(): String? {
        if (prefs.getLong("selected_feeling_day", Long.MIN_VALUE) != currentDayKey()) {
            clearSelectedFeeling()
            return null
        }
        return prefs.getString("selected_feeling", null)
    }

    fun setSelectedFeeling(feeling: String) {
        prefs.edit()
            .putString("selected_feeling", feeling)
            .putLong("selected_feeling_day", currentDayKey())
            .apply()
    }

    /**
     * Picks today's verse for a feeling without repeats: the same verse all day, and a new one
     * each day that has not been shown for this feeling until every verse has been seen once.
     */
    fun pickFeelingAyahId(feeling: String, candidateIds: List<String>): String? {
        if (candidateIds.isEmpty()) return null
        val day = currentDayKey()
        val todayKey = "feeling_ayah_today_$feeling"
        val seenKey = "feeling_ayah_seen_$feeling"
        prefs.getString(todayKey, null)?.split('|', limit = 2)?.takeIf { it.size == 2 }?.let { (storedDay, id) ->
            if (storedDay.toLongOrNull() == day && id in candidateIds) return id
        }
        val seen = prefs.getStringSet(seenKey, emptySet()).orEmpty().filter { it in candidateIds }.toSet()
        val unseen = candidateIds.filterNot { it in seen }
        val chosen = unseen.ifEmpty { candidateIds }.random()
        // Once every verse has been shown, start a new round with today's pick.
        val newSeen = if (unseen.isEmpty()) setOf(chosen) else seen + chosen
        prefs.edit()
            .putString(todayKey, "$day|$chosen")
            .putStringSet(seenKey, newSeen)
            .apply()
        return chosen
    }

    fun clearSelectedFeeling() {
        prefs.edit()
            .remove("selected_feeling")
            .remove("selected_feeling_day")
            .apply()
    }

    fun isNotificationsEnabled(): Boolean {
        return prefs.getBoolean("notifications_enabled", true)
    }

    fun setNotificationsEnabled(enabled: Boolean) {
        prefs.edit().putBoolean("notifications_enabled", enabled).apply()
    }

    fun getMorningNotificationTime(): String {
        return prefs.getString("morning_notif_time", "07:00") ?: "07:00"
    }

    fun setMorningNotificationTime(time: String) {
        prefs.edit().putString("morning_notif_time", time).apply()
    }

    fun getEveningNotificationTime(): String {
        return prefs.getString("evening_notif_time", "18:00") ?: "18:00"
    }

    fun setEveningNotificationTime(time: String) {
        prefs.edit().putString("evening_notif_time", time).apply()
    }

    fun isFridayKahfReminderEnabled(): Boolean =
        prefs.getBoolean("friday_kahf_reminder_enabled", true)

    fun setFridayKahfReminderEnabled(enabled: Boolean) {
        prefs.edit().putBoolean("friday_kahf_reminder_enabled", enabled).apply()
    }

    fun getFridayKahfReminderTime(): String =
        prefs.getString("friday_kahf_reminder_time", "09:00") ?: "09:00"

    fun setFridayKahfReminderTime(time: String) {
        prefs.edit().putString("friday_kahf_reminder_time", time).apply()
    }

    fun markAdhkarCompletedToday(categoryId: String) {
        prefs.edit().putLong(completionKey(categoryId), currentDayKey()).apply()
    }

    fun isAdhkarCompletedToday(categoryId: String): Boolean {
        return prefs.getLong(completionKey(categoryId), Long.MIN_VALUE) == currentDayKey()
    }

    fun getDailyChecklistCompletedIds(dayKey: Long = currentDayKey()): Set<String> {
        migrateLegacyDailyChecklistIfNeeded()
        return prefs.getStringSet(checklistKey(dayKey), emptySet())?.toSet().orEmpty()
    }

    /** Completed checklist items for every stored day, keyed by local-midnight millis. */
    fun getAllChecklistCompletionCounts(): Map<Long, Int> {
        migrateLegacyDailyChecklistIfNeeded()
        return prefs.all.mapNotNull { (key, value) ->
            val day = key.removePrefix("daily_checklist_").takeIf { it != key }?.toLongOrNull() ?: return@mapNotNull null
            val count = (value as? Set<*>)?.size ?: 0
            if (count > 0) day to count else null
        }.toMap()
    }

    fun getChecklistCompletionCounts(days: Int): Map<Long, Int> {
        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        return buildMap {
            repeat(days) {
                val dayKey = calendar.timeInMillis
                put(dayKey, getDailyChecklistCompletedIds(dayKey).size)
                calendar.add(Calendar.DAY_OF_YEAR, -1)
            }
        }
    }

    fun setDailyChecklistItemCompleted(
        dayKey: Long,
        itemId: String,
        completed: Boolean
    ): Set<String> {
        val updated = getDailyChecklistCompletedIds(dayKey).toMutableSet().apply {
            if (completed) add(itemId) else remove(itemId)
        }
        prefs.edit()
            .putStringSet(checklistKey(dayKey), updated)
            .apply()
        return updated.toSet()
    }

    private fun migrateLegacyDailyChecklistIfNeeded() {
        val legacyDay = prefs.getLong("daily_checklist_day", Long.MIN_VALUE)
        val legacyItems = prefs.getStringSet("daily_checklist_completed", null)?.toSet()
        if (legacyItems != null && legacyDay == currentDayKey()) {
            prefs.edit().putStringSet(checklistKey(currentDayKey()), legacyItems).apply()
        }
        if (legacyDay != Long.MIN_VALUE || legacyItems != null) {
            prefs.edit()
                .remove("daily_checklist_completed")
                .remove("daily_checklist_day")
                .apply()
        }
    }

    private fun checklistKey(dayKey: Long) = "daily_checklist_$dayKey"

    private fun getQuranMap(key: String): Map<String, String> = runCatching {
        val objectValue = JSONObject(prefs.getString(key, "{}").orEmpty())
        buildMap {
            val keys = objectValue.keys()
            while (keys.hasNext()) {
                val verseId = keys.next()
                put(verseId, objectValue.getString(verseId))
            }
        }
    }.getOrDefault(emptyMap())

    private fun updateQuranMap(key: String, verseId: String, value: String?) {
        val updated = getQuranMap(key).toMutableMap().apply {
            if (value == null) remove(verseId) else put(verseId, value)
        }
        val serialized = JSONObject(updated as Map<*, *>).toString()
        prefs.edit().putString(key, serialized).apply()
    }

    private fun completionKey(categoryId: String) = "${categoryId}_completed_day"

    private fun currentDayKey(): Long {
        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        return calendar.timeInMillis
    }
}
