package com.example

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import androidx.test.core.app.ApplicationProvider
import com.example.data.repository.PreferenceRepository
import com.example.prayer.*
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [36])
class PrayerCountdownNotificationTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val prefs get() = PreferenceRepository(context)
    private val alarms get() = shadowOf(context.getSystemService(Context.ALARM_SERVICE) as AlarmManager)
    private val notifications get() = shadowOf(context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)

    @Before fun reset() {
        context.getSharedPreferences("nour_adhkar_prefs", 0).edit().clear().commit()
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
    }

    @Test fun defaultOnWorksWithoutChoosingAnyAdhanSoundOrPrayer() {
        assertTrue(prefs.isPrayerCountdownEnabled())
        assertEquals(DEFAULT_ADHAN_SOUND_ID, prefs.getAdhanSound().id)
        prefs.setAdhanSound(AdhanSound(""))
        assertFalse(prefs.getAdhanSound().isSelected)
        assertTrue(prefs.getAdhanPrayers().isEmpty())
        prefs.setPrayerSettings(PrayerSettings("تهران", 35.6892, 51.3890))
        PrayerCountdownNotification(context).refresh()
        val notification = notifications.getNotification(6400)!!
        assertTrue(notification.extras.getBoolean(Notification.EXTRA_SHOW_CHRONOMETER))
        assertTrue(notification.extras.getBoolean(Notification.EXTRA_CHRONOMETER_COUNT_DOWN))
        assertNotNull(notification.deleteIntent)
        assertEquals(1, alarms.scheduledAlarms.size)
        PrayerCountdownNotification(context).refresh()
        assertEquals(1, alarms.scheduledAlarms.size)
    }

    @Test fun dismissPersistsOffAndLaterRefreshDoesNotResurrectIt() {
        prefs.setPrayerSettings(PrayerSettings("تهران", 35.6892, 51.3890))
        PrayerCountdownNotification(context).refresh()
        PrayerCountdownReceiver().onReceive(context, Intent(PrayerCountdownNotification.ACTION_DISMISS))
        assertFalse(PreferenceRepository(context).isPrayerCountdownEnabled())
        assertNull(notifications.getNotification(6400))
        assertTrue(alarms.scheduledAlarms.isEmpty())
        PrayerCountdownReceiver().onReceive(context, Intent(PrayerCountdownNotification.ACTION_REFRESH))
        assertNull(notifications.getNotification(6400))
        prefs.setPrayerCountdownEnabled(true)
        PrayerCountdownNotification(context).refresh()
        assertNotNull(notifications.getNotification(6400))
    }

    @Test fun missingLocationDoesNotPostOrScheduleSampleTimes() {
        PrayerCountdownNotification(context).refresh()
        assertNull(notifications.getNotification(6400))
        assertTrue(alarms.scheduledAlarms.isEmpty())
    }
}
