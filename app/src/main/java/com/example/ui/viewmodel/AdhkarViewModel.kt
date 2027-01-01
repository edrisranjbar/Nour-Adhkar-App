package com.example.ui.viewmodel

import com.example.ui.language.english
import android.app.Application
import android.content.Context
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.compose.runtime.snapshotFlow
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.data.local.AdhkarDatabase
import com.example.audio.ChecklistCompletionSound
import com.example.data.local.DhikrProgressEntity
import com.example.data.local.TasbihSessionEntity
import com.example.data.model.AdhkarData
import com.example.data.model.AdhkarSearchIndex
import com.example.data.model.AdhkarSearchResult
import com.example.data.model.AyahOfTheDay
import com.example.data.model.DhikrItem
import com.example.data.model.EmotionalAyah
import com.example.data.model.UserFeeling
import com.example.data.repository.AdhkarRepository
import com.example.data.repository.PreferenceRepository
import com.example.data.repository.QazaRepository
import com.example.notifications.AdhkarNotificationManager
import com.example.qaza.FastingState
import com.example.ui.language.text
import com.example.widget.ChecklistWidgetProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import java.util.Calendar

class AdhkarViewModel(application: Application) : AndroidViewModel(application) {

    private val database = AdhkarDatabase.getDatabase(application)
    private val repository = AdhkarRepository(database.dhikrProgressDao(), database.tasbihSessionDao())
    private val prefs = PreferenceRepository(application)
    private val _quranFocusMode = MutableStateFlow(false)
    val quranFocusMode = _quranFocusMode.asStateFlow()
    fun setQuranFocusMode(enabled: Boolean) { _quranFocusMode.value = enabled }
    private val checklistTasks = com.example.data.repository.ChecklistTaskRepository(application)
    private val _personalChecklistTasks = MutableStateFlow(checklistTasks.all())
    val personalChecklistTasks = _personalChecklistTasks.asStateFlow()
    fun saveChecklistTask(task: com.example.data.repository.ChecklistTask) {
        checklistTasks.save(task)
        refreshPersonalTasks()
    }
    fun deleteChecklistTask(id: String) {
        checklistTasks.delete(id)
        refreshPersonalTasks()
    }
    fun completeChecklistTask(task: com.example.data.repository.ChecklistTask, completed: Boolean) {
        checklistTasks.save(task.copy(completedPeriod = if (completed) task.period() else ""))
        setDailyChecklistItemCompleted("personal_${task.id}", completed)
        refreshPersonalTasks()
    }
    private fun refreshPersonalTasks() {
        _personalChecklistTasks.value = checklistTasks.all()
        ChecklistWidgetProvider.updateAll(getApplication())
        com.example.data.repository.ProgressSyncRepository.sync(getApplication())
    }
    private val notificationManager = AdhkarNotificationManager(application)

    private val _homeShortcuts = MutableStateFlow(prefs.getHomeShortcuts())
    val homeShortcuts = _homeShortcuts.asStateFlow()
    fun setHomeShortcuts(ids: List<String>) {
        prefs.setHomeShortcuts(ids)
        _homeShortcuts.value = prefs.getHomeShortcuts()
    }

    private val _onboardingComplete = MutableStateFlow(prefs.isOnboardingComplete())
    val onboardingComplete = _onboardingComplete.asStateFlow()

    fun completeOnboarding() {
        prefs.setOnboardingComplete(true)
        _onboardingComplete.value = true
    }

    private val _appLanguage = MutableStateFlow(prefs.getAppLanguage())
    val appLanguage = _appLanguage.asStateFlow()
    fun setAppLanguage(language: com.example.ui.language.AppLanguage) {
        prefs.setAppLanguage(language)
        _appLanguage.value = language
        com.example.prayer.PrayerCountdownNotification(getApplication()).refresh()
        ChecklistWidgetProvider.updateAll(getApplication())
    }

    private val _adhanSound = MutableStateFlow(prefs.getAdhanSound())
    private val _prayerCountdownEnabled = MutableStateFlow(prefs.isPrayerCountdownEnabled())
    val prayerCountdownEnabled = _prayerCountdownEnabled.asStateFlow()
    private val stopObservingPrayerCountdown = prefs.observePrayerCountdownEnabled {
        _prayerCountdownEnabled.value = it
    }
    fun refreshPrayerCountdownPreference() {
        _prayerCountdownEnabled.value = prefs.isPrayerCountdownEnabled()
    }
    fun setPrayerCountdownEnabled(enabled: Boolean) {
        prefs.setPrayerCountdownEnabled(enabled)
        _prayerCountdownEnabled.value = enabled
        com.example.prayer.PrayerCountdownNotification(getApplication()).refresh()
    }
    val adhanSound = _adhanSound.asStateFlow()
    fun setAdhanSound(sound: com.example.prayer.AdhanSound) {
        prefs.setAdhanSound(sound)
        _adhanSound.value = sound
        com.example.prayer.AdhanScheduler(getApplication()).reschedule()
    }

    private val _adhanVolume = MutableStateFlow(prefs.getAdhanVolume())
    val adhanVolume = _adhanVolume.asStateFlow()
    /** Saved in steps of 10%; an adhan or preview that is playing changes at once. */
    fun setAdhanVolume(volume: Float) {
        val stepped = (Math.round(volume * 10) / 10f).coerceIn(0.1f, 1f)
        prefs.setAdhanVolume(stepped)
        _adhanVolume.value = stepped
        com.example.prayer.AdhanAlertService.applyVolume(stepped)
    }

    private val _adhanPrayers = MutableStateFlow(prefs.getAdhanPrayers())
    val adhanPrayers = _adhanPrayers.asStateFlow()
    fun setAdhanPrayer(prayer: com.example.prayer.AdhanPrayer, enabled: Boolean) {
        prefs.setAdhanPrayer(prayer, enabled)
        _adhanPrayers.value = prefs.getAdhanPrayers()
        com.example.prayer.AdhanScheduler(getApplication()).reschedule()
    }

    private val _postPrayerReminderPrayers = MutableStateFlow(prefs.getPostPrayerReminderPrayers())
    val postPrayerReminderPrayers = _postPrayerReminderPrayers.asStateFlow()
    fun setPostPrayerReminderEnabled(enabled: Boolean) {
        prefs.setPostPrayerReminderEnabled(enabled)
        _postPrayerReminderPrayers.value = prefs.getPostPrayerReminderPrayers()
        com.example.prayer.PostPrayerReminderScheduler(getApplication()).reschedule()
    }

    private val _prayerSettings = MutableStateFlow(prefs.getPrayerSettings())
    val prayerSettings = _prayerSettings.asStateFlow()
    private val _settingsSection = MutableStateFlow(0)
    val settingsSection = _settingsSection.asStateFlow()
    fun selectSettingsSection(index: Int) { _settingsSection.value = index.coerceIn(0, 2) }
    fun openPrayerSettings() {
        _settingsSection.value = 2
        selectTab("settings")
    }
    fun updatePrayerSettings(value: com.example.prayer.PrayerSettings) {
        require(value.isValid())
        prefs.setPrayerSettings(value)
        _prayerSettings.value = value
        _prayerPlaces.value = prefs.getPrayerPlaces()
        com.example.prayer.AdhanScheduler(getApplication()).reschedule()
    }

    // Saved prayer places; the active one drives prayer times everywhere (see PrayerPlaces).
    private val _prayerPlaces = MutableStateFlow(prefs.getPrayerPlaces())
    val prayerPlaces: StateFlow<com.example.prayer.PrayerPlaces> = _prayerPlaces.asStateFlow()

    /** True while Settings shows the editor for a new place instead of the active one. */
    private val _addingPlace = MutableStateFlow(false)
    val addingPlace: StateFlow<Boolean> = _addingPlace.asStateFlow()

    private fun applyPlaces(places: com.example.prayer.PrayerPlaces) {
        prefs.setPrayerPlaces(places)
        _prayerPlaces.value = places
        _prayerSettings.value = prefs.getPrayerSettings()
        com.example.prayer.AdhanScheduler(getApplication()).reschedule()
    }

    fun switchPlace(id: String) = applyPlaces(_prayerPlaces.value.activate(id))

    fun startAddingPlace() {
        _addingPlace.value = true
        openPrayerSettings()
    }

    fun cancelAddingPlace() { _addingPlace.value = false }

    /** Saves a new place and makes it active. */
    fun addPlace(name: String, settings: com.example.prayer.PrayerSettings) {
        require(settings.isValid())
        applyPlaces(_prayerPlaces.value.add(
            com.example.prayer.PrayerPlace(java.util.UUID.randomUUID().toString(), name.trim().ifBlank { settings.location }, settings)
        ))
        _addingPlace.value = false
    }

    fun renamePlace(id: String, name: String) {
        val place = _prayerPlaces.value.places.firstOrNull { it.id == id } ?: return
        if (name.isBlank()) return
        applyPlaces(_prayerPlaces.value.update(place.copy(name = name.trim())))
    }

    fun movePlace(id: String, delta: Int) = applyPlaces(_prayerPlaces.value.move(id, delta))

    /** Removes a place and returns the previous state so the caller can offer undo. */
    fun removePlace(id: String): com.example.prayer.PrayerPlaces {
        val before = _prayerPlaces.value
        applyPlaces(before.remove(id))
        return before
    }

    fun restorePlaces(places: com.example.prayer.PrayerPlaces) = applyPlaces(places)

    // Navigation and Search State
    private val _currentTab = MutableStateFlow("home")
    val currentTab: StateFlow<String> = _currentTab.asStateFlow()

    private val _selectedCategoryId = MutableStateFlow<String?>(null)
    val selectedCategoryId: StateFlow<String?> = _selectedCategoryId.asStateFlow()

    private val _searchQuery = MutableStateFlow("")
    val searchQuery: StateFlow<String> = _searchQuery.asStateFlow()

    // Preferences State
    private val _fontScale = MutableStateFlow(prefs.getFontScale())
    val fontScale: StateFlow<Float> = _fontScale.asStateFlow()

    private val _darkModeEnabled = MutableStateFlow(prefs.isDarkModeEnabled())
    val darkModeEnabled: StateFlow<Boolean> = _darkModeEnabled.asStateFlow()

    private val _customDhikr = MutableStateFlow(prefs.getCustomDhikr())
    val customDhikr: StateFlow<List<String>> = _customDhikr.asStateFlow()

    private val _favoriteDhikrKeys = MutableStateFlow(prefs.getFavoriteDhikrKeys())
    val favoriteDhikrKeys: StateFlow<Set<String>> = _favoriteDhikrKeys.asStateFlow()

    private val _activityDayKeys = MutableStateFlow(prefs.getActivityDayKeys())
    val activityDayKeys: StateFlow<Set<Long>> = _activityDayKeys.asStateFlow()

    // Statistics page (آمار من): loaded on demand, aggregated off the main thread.
    private val _statsInput = MutableStateFlow<com.example.stats.StatsInput?>(null)
    val statsInput: StateFlow<com.example.stats.StatsInput?> = _statsInput.asStateFlow()

    fun refreshStats() {
        viewModelScope.launch(kotlinx.coroutines.Dispatchers.Default) {
            val zone = java.util.TimeZone.getDefault()
            fun jdn(millis: Long) = com.example.calendar.Gregorian.jdnOf(millis, zone)
            val sessions = repository.getAllTasbihSessions()
            val tasbih = HashMap<Int, Int>()
            sessions.forEach { tasbih.merge(jdn(it.timestamp), it.count.coerceAtLeast(0), Int::plus) }
            val checklist = prefs.getAllChecklistCompletionCounts().mapKeys { (day, _) -> jdn(day) }
            // Same notion of an active day as the streak: activity keys, any tasbih session, or dhikr progress.
            val active = HashSet<Int>()
            _activityDayKeys.value.forEach { active += jdn(it) }
            sessions.forEach { active += jdn(it.timestamp) }
            allProgress.value.filter { it.currentCount > 0 }.forEach { active += jdn(it.lastUpdated) }
            _statsInput.value = com.example.stats.StatsInput(
                todayJdn = jdn(System.currentTimeMillis()),
                tasbihByDay = tasbih,
                checklistByDay = checklist,
                activeDays = active
            )
        }
    }

    private val _hijriOffset = MutableStateFlow(prefs.getHijriOffset())
    val hijriOffset: StateFlow<Int> = _hijriOffset.asStateFlow()

    fun setHijriOffset(days: Int) {
        prefs.setHijriOffset(days)
        _hijriOffset.value = prefs.getHijriOffset()
    }

    private val _vibrationEnabled = MutableStateFlow(prefs.isVibrationEnabled())
    val vibrationEnabled: StateFlow<Boolean> = _vibrationEnabled.asStateFlow()

    private val _soundEnabled = MutableStateFlow(prefs.isSoundEnabled())
    val soundEnabled: StateFlow<Boolean> = _soundEnabled.asStateFlow()

    private val _notificationsEnabled = MutableStateFlow(prefs.isNotificationsEnabled())
    val notificationsEnabled: StateFlow<Boolean> = _notificationsEnabled.asStateFlow()

    private val _morningTime = MutableStateFlow(prefs.getMorningNotificationTime())
    val morningTime: StateFlow<String> = _morningTime.asStateFlow()

    private val _eveningTime = MutableStateFlow(prefs.getEveningNotificationTime())
    val eveningTime: StateFlow<String> = _eveningTime.asStateFlow()

    private val _fridayKahfReminderEnabled = MutableStateFlow(prefs.isFridayKahfReminderEnabled())
    val fridayKahfReminderEnabled: StateFlow<Boolean> = _fridayKahfReminderEnabled.asStateFlow()

    private val _fridayKahfReminderTime = MutableStateFlow(prefs.getFridayKahfReminderTime())
    val fridayKahfReminderTime: StateFlow<String> = _fridayKahfReminderTime.asStateFlow()

    private val _dailyChecklistCompletedIds = MutableStateFlow(prefs.getDailyChecklistCompletedIds())
    val dailyChecklistCompletedIds: StateFlow<Set<String>> = _dailyChecklistCompletedIds.asStateFlow()

    private val _checklistCompletionCounts = MutableStateFlow(prefs.getChecklistCompletionCounts(30))
    val checklistCompletionCounts: StateFlow<Map<Long, Int>> = _checklistCompletionCounts.asStateFlow()

    // Dynamic Ayah of the Day
    val ayahOfTheDay: AyahOfTheDay = getRotatedAyah()

    private val _selectedFeeling = MutableStateFlow(UserFeeling.fromStorageKey(prefs.getSelectedFeeling()))
    val selectedFeeling: StateFlow<UserFeeling?> = _selectedFeeling.asStateFlow()
    private val _emotionalAyah = MutableStateFlow(getEmotionalAyah(_selectedFeeling.value))
    val emotionalAyah: StateFlow<EmotionalAyah?> = _emotionalAyah.asStateFlow()

    // Active Category Adhkar Flow
    @OptIn(ExperimentalCoroutinesApi::class)
    val currentCategoryAdhkar: StateFlow<List<DhikrItem>> = _selectedCategoryId
        .flatMapLatest { id ->
            if (id != null) {
                repository.getAdhkarByCategory(id)
            } else {
                flowOf(emptyList())
            }
        }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    val allProgress: StateFlow<List<DhikrProgressEntity>> = repository.getAllProgress()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    private val lastDhikrDay = MutableStateFlow(prefs.lastDhikrDay())

    private val searchIndex = snapshotFlow { AdhkarData.categories to AdhkarData.adhkarList }
        .combine(_appLanguage) { (categories, items), language ->
            AdhkarSearchIndex(categories, items, language::text, language.showPersianTranslation) { item ->
                item.english(language)?.let { "${it.name} ${it.meaning}" }
            }
        }

    internal val searchResults = _searchQuery.combine(searchIndex) { query, index -> index.search(query) }
        .flowOn(Dispatchers.Default)
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), AdhkarSearchResult())

    // Missed fasts (qaza)
    private val qazaRepository = QazaRepository(application)
    private val _qaza = MutableStateFlow(qazaRepository.load())
    val qaza: StateFlow<FastingState> = _qaza.asStateFlow()

    private fun updateQaza(change: (FastingState) -> FastingState): FastingState {
        val updated = qazaRepository.update(change)
        _qaza.value = updated
        return updated
    }

    fun qazaSetTotal(total: Int) {
        updateQaza { it.setTotal(total) }
    }

    /** Making up a fast is worship activity, so it counts for today's streak. */
    fun qazaMarkMadeUp() {
        val before = _qaza.value.madeUp
        val after = updateQaza { it.markMadeUp(System.currentTimeMillis()) }.madeUp
        if (after > before) _activityDayKeys.value = prefs.markActivityToday()
    }

    fun qazaUndoMadeUp() {
        updateQaza { it.undoMadeUp() }
    }

    // Virtual Tasbih State
    private val _selectedTasbihDhikr = MutableStateFlow(prefs.getSelectedTasbihDhikr())
    val selectedTasbihDhikr: StateFlow<String> = _selectedTasbihDhikr.asStateFlow()

    private val _tasbihCounts = MutableStateFlow(prefs.getTasbihCounts())
    val tasbihCounts: StateFlow<Map<String, Int>> = _tasbihCounts.asStateFlow()

    private val _tasbihCount = MutableStateFlow(_tasbihCounts.value[_selectedTasbihDhikr.value] ?: 0)
    val tasbihCount: StateFlow<Int> = _tasbihCount.asStateFlow()

    val recentTasbihSessions: StateFlow<List<TasbihSessionEntity>> = repository.getRecentTasbihSessions()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    private val toneGenerator = try {
        ToneGenerator(AudioManager.STREAM_NOTIFICATION, 60)
    } catch (e: Exception) {
        null
    }

    init {
        viewModelScope.launch {
            com.example.data.repository.ProgressSyncRepository.restored.collect {
                _personalChecklistTasks.value = checklistTasks.all()
                _activityDayKeys.value = prefs.getActivityDayKeys()
                _dailyChecklistCompletedIds.value = prefs.getDailyChecklistCompletedIds()
                _checklistCompletionCounts.value = prefs.getChecklistCompletionCounts(30)
                _favoriteDhikrKeys.value = prefs.getFavoriteDhikrKeys()
                _customDhikr.value = prefs.getCustomDhikr()
                _qaza.value = qazaRepository.load()
                _tasbihCounts.value = prefs.getTasbihCounts()
                _tasbihCount.value = _tasbihCounts.value[_selectedTasbihDhikr.value] ?: 0
            }
        }
        // Initial scheduling on app startup
        notificationManager.scheduleReminders()
        viewModelScope.launch {
            while (true) {
                val now = Calendar.getInstance()
                val nextDay = (now.clone() as Calendar).apply {
                    add(Calendar.DAY_OF_YEAR, 1)
                    set(Calendar.HOUR_OF_DAY, 0)
                    set(Calendar.MINUTE, 0)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                delay((nextDay.timeInMillis - now.timeInMillis).coerceAtLeast(1_000L))
                prefs.clearSelectedFeeling()
                _selectedFeeling.value = null
                _emotionalAyah.value = null
                _dailyChecklistCompletedIds.value = prefs.getDailyChecklistCompletedIds()
                _checklistCompletionCounts.value = prefs.getChecklistCompletionCounts(30)
            }
        }
    }
    private val checklistCompletionSound = ChecklistCompletionSound()

    // Navigation triggers
    fun selectTab(tab: String) {
        _currentTab.value = tab
        _selectedCategoryId.value = null // clear any active category stack
    }

    fun selectCategory(categoryId: String?) {
        _selectedCategoryId.value = categoryId
    }

    fun leaveCategory(categoryId: String) {
        _selectedCategoryId.value = null
        viewModelScope.launch {
            repository.resetCompletedProgress(categoryId)
        }
    }

    fun updateSearchQuery(query: String) {
        _searchQuery.value = query
    }

    // Count operations
    fun incrementDhikr(categoryId: String, dhikrId: Int, targetCount: Int) {
        viewModelScope.launch {
            _activityDayKeys.value = prefs.markActivityToday()
            lastDhikrDay.value = prefs.markDhikrToday()
            val categoryCompleted = repository.incrementDhikrCount(categoryId, dhikrId, targetCount)
            if (categoryCompleted) {
                prefs.markAdhkarCompletedToday(categoryId)
            }
            playCountSound()
        }
    }

    fun resetCategoryProgress(categoryId: String) {
        viewModelScope.launch {
            repository.resetCategoryProgress(categoryId)
        }
    }

    fun resetSingleDhikr(categoryId: String, dhikrId: Int) {
        viewModelScope.launch {
            repository.resetSingleDhikr(categoryId, dhikrId)
        }
    }

    fun decrementDhikr(categoryId: String, dhikrId: Int) {
        viewModelScope.launch {
            repository.decrementDhikrCount(categoryId, dhikrId)
        }
    }

    // Tasbih triggers
    fun incrementTasbih() {
        lastDhikrDay.value = prefs.markDhikrToday()
        val currentDhikr = _selectedTasbihDhikr.value
        val newCount = (_tasbihCounts.value[currentDhikr] ?: 0) + 1
        val updatedMap = _tasbihCounts.value.toMutableMap().apply {
            put(currentDhikr, newCount)
        }
        _tasbihCounts.value = updatedMap
        _tasbihCount.value = newCount
        prefs.setTasbihCount(currentDhikr, newCount)
        playHapticAndAudio()
    }

    fun resetTasbih() {
        setTasbihCount(_selectedTasbihDhikr.value, 0)
    }

    fun saveTasbihSession() {
        val count = _tasbihCount.value
        val name = _selectedTasbihDhikr.value
        if (count > 0) {
            viewModelScope.launch {
                repository.saveTasbihSession(name, count)
                _activityDayKeys.value = prefs.markActivityToday()
                // Deduct the saved taps from the dhikr that was saved, not whichever dhikr is
                // selected now: the user may have switched or kept tapping during the save.
                setTasbihCount(name, (_tasbihCounts.value[name] ?: 0) - count)
            }
        }
    }

    private fun setTasbihCount(dhikr: String, count: Int) {
        val remaining = count.coerceAtLeast(0)
        _tasbihCounts.value = _tasbihCounts.value.toMutableMap().apply {
            if (remaining > 0) put(dhikr, remaining) else remove(dhikr)
        }
        if (_selectedTasbihDhikr.value == dhikr) _tasbihCount.value = remaining
        prefs.setTasbihCount(dhikr, remaining)
    }

    fun deleteTasbihSession(id: Int) {
        viewModelScope.launch {
            repository.deleteTasbihSession(id)
        }
    }

    fun selectTasbihDhikr(dhikr: String) {
        _selectedTasbihDhikr.value = dhikr
        prefs.setSelectedTasbihDhikr(dhikr)
        _tasbihCount.value = _tasbihCounts.value[dhikr] ?: 0
    }

    fun addCustomDhikr(text: String) {
        val normalized = text.trim()
        if (normalized.isEmpty()) return
        _customDhikr.value = prefs.addCustomDhikr(normalized)
        selectTasbihDhikr(normalized)
    }

    fun removeCustomDhikr(text: String, fallbackDhikr: String) {
        _customDhikr.value = prefs.removeCustomDhikr(text)
        setTasbihCount(text, 0)
        if (_selectedTasbihDhikr.value == text) {
            selectTasbihDhikr(fallbackDhikr)
        }
    }

    fun toggleFavoriteDhikr(categoryId: String, dhikrId: Int) {
        _favoriteDhikrKeys.value = prefs.toggleFavoriteDhikr("$categoryId:$dhikrId")
    }

    // Preferences controllers
    fun updateFontScale(scale: Float) {
        prefs.setFontScale(scale)
        _fontScale.value = scale
    }

    fun setDarkModeEnabled(enabled: Boolean) {
        prefs.setDarkModeEnabled(enabled)
        _darkModeEnabled.value = enabled
    }

    fun setVibrationEnabled(enabled: Boolean) {
        prefs.setVibrationEnabled(enabled)
        _vibrationEnabled.value = enabled
    }

    fun setSoundEnabled(enabled: Boolean) {
        prefs.setSoundEnabled(enabled)
        _soundEnabled.value = enabled
    }

    fun setNotificationsEnabled(enabled: Boolean) {
        prefs.setNotificationsEnabled(enabled)
        _notificationsEnabled.value = enabled
        notificationManager.scheduleReminders()
    }

    fun updateMorningTime(time: String) {
        prefs.setMorningNotificationTime(time)
        _morningTime.value = time
        notificationManager.scheduleReminders()
    }

    fun updateEveningTime(time: String) {
        prefs.setEveningNotificationTime(time)
        _eveningTime.value = time
        notificationManager.scheduleReminders()
    }

    fun scheduleTestReminder() {
        notificationManager.scheduleTestReminder()
    }

    fun triggerTestNotification() {
        notificationManager.triggerTestNotification()
    }

    fun setFridayKahfReminderEnabled(enabled: Boolean) {
        prefs.setFridayKahfReminderEnabled(enabled)
        _fridayKahfReminderEnabled.value = enabled
        notificationManager.scheduleReminders()
    }

    fun updateFridayKahfReminderTime(time: String) {
        prefs.setFridayKahfReminderTime(time)
        _fridayKahfReminderTime.value = time
        notificationManager.scheduleReminders()
    }

    fun setDailyChecklistItemCompleted(itemId: String, completed: Boolean) {
        _dailyChecklistCompletedIds.value =
            prefs.setChecklistItemWithActivity(
                dayKey = currentChecklistDayKey(),
                itemId = itemId,
                completed = completed
            )
        _checklistCompletionCounts.value = prefs.getChecklistCompletionCounts(30)
        _activityDayKeys.value = prefs.getActivityDayKeys()
        ChecklistWidgetProvider.updateAll(getApplication())
        if (completed && _soundEnabled.value) checklistCompletionSound.play()
    }

    /** Re-reads state the home-screen widget may have changed while the app was in the background. */
    fun reloadWidgetChangedState() {
        _personalChecklistTasks.value = checklistTasks.all()
        _dailyChecklistCompletedIds.value = prefs.getDailyChecklistCompletedIds()
        _checklistCompletionCounts.value = prefs.getChecklistCompletionCounts(30)
        _activityDayKeys.value = prefs.getActivityDayKeys()
    }

    private fun currentChecklistDayKey(): Long = Calendar.getInstance().apply {
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    fun selectFeeling(feeling: UserFeeling) {
        prefs.setSelectedFeeling(feeling.storageKey)
        _selectedFeeling.value = feeling
        _emotionalAyah.value = getEmotionalAyah(feeling)
    }

    // Also recognize progress already recorded today before installing this version.
    internal val hasDhikrToday = combine(
        lastDhikrDay, allProgress, recentTasbihSessions, repository.dayTicker()
    ) { markedDay, rows, sessions, now ->
        val start = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        markedDay == start ||
            rows.any { it.currentCount > 0 && it.lastUpdated in start..now } ||
            sessions.any { it.count > 0 && it.timestamp in start..now }
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000, 0), false)

    fun clearAllUserData() {
        viewModelScope.launch {
            repository.resetAllProgress()
            repository.clearTasbihHistory()
            prefs.clearDhikrDay()
            lastDhikrDay.value = 0L
            prefs.clearTasbihCounts()
            _tasbihCounts.value = emptyMap()
            _tasbihCount.value = 0
        }
    }

    private fun getRotatedAyah(): AyahOfTheDay {
        val dayOfYear = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
        val index = dayOfYear % AdhkarData.ayatList.size
        return AdhkarData.ayatList[index]
    }

    private fun getEmotionalAyah(feeling: UserFeeling?): EmotionalAyah? {
        if (feeling == null) return null
        val choices = AdhkarData.emotionalAyat.filter { it.feeling == feeling }
        val id = prefs.pickFeelingAyahId(feeling.storageKey, choices.map { it.id }) ?: return null
        return choices.first { it.id == id }
    }

    private fun playHapticAndAudio() {
        vibrate(50L)
        playCountSound()
    }

    /** Adhkar counters use sound; only advancing to another dhikr uses vibration. */
    fun vibrateForNextDhikr() {
        vibrate(100L)
    }

    private fun vibrate(durationMillis: Long) {
        // Haptic feedback
        if (_vibrationEnabled.value) {
            try {
                val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val vibratorManager = getApplication<Application>().getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                    vibratorManager.defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    getApplication<Application>().getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                }

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createOneShot(durationMillis, VibrationEffect.DEFAULT_AMPLITUDE))
                } else {
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(durationMillis)
                }
            } catch (e: Exception) {
                // ignore haptic exception to prevent any potential crash
            }
        }

    }

    private fun playCountSound() {
        // Sound feedback
        if (_soundEnabled.value) {
            try {
                toneGenerator?.startTone(ToneGenerator.TONE_PROP_BEEP, 80)
            } catch (e: Exception) {
                // ignore
            }
        }
    }

    override fun onCleared() {
        stopObservingPrayerCountdown()
        checklistCompletionSound.release()
        toneGenerator?.release()
        super.onCleared()
    }
}
