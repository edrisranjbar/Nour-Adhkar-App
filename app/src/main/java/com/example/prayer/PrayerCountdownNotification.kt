package com.example.prayer

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.example.MainActivity
import com.example.R
import com.example.data.repository.PreferenceRepository
import com.example.ui.language.text
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/** System-rendered countdown: no per-second work, network, playback or foreground service. */
class PrayerCountdownNotification(private val context: Context) {
    fun refresh() {
        val prefs = PreferenceRepository(context)
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val refresh = pending(ACTION_REFRESH, ID)
        alarms.cancel(refresh)
        val notifications = NotificationManagerCompat.from(context)
        val next = if (prefs.isPrayerCountdownEnabled() && areNotificationsAllowed(context))
            nextPrayerCountdown(prefs.getPrayerSettings(), System.currentTimeMillis()) else null
        if (next == null) {
            manager.cancel(ID)
            return
        }
        val language = prefs.getAppLanguage()
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(
                CHANNEL, language.text("شمارش معکوس نماز بعدی"), NotificationManager.IMPORTANCE_LOW
            ).apply { setSound(null, null); enableVibration(false); setShowBadge(false) })
            if (manager.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) {
                manager.cancel(ID)
                return
            }
        }
        val (prayer, time) = next
        val clock = SimpleDateFormat("HH:mm", Locale.forLanguageTag(language.localeTag)).apply {
            timeZone = TimeZone.getTimeZone(prefs.getPrayerSettings().zone)
        }.format(Date(time))
        val open = PendingIntent.getActivity(context, ID, Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(com.example.widget.PrayerTimesWidgetProvider.EXTRA_OPEN_PRAYERS, true)
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val dismiss = pending(ACTION_DISMISS, ID + 1)
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification_adhkar)
            .setContentTitle(language.text("نماز بعدی") + ": " + language.text(prayer.label))
            .setContentText(prefs.getPrayerSettings().location + " · " + clock)
            .setWhen(time).setShowWhen(true).setUsesChronometer(true).setChronometerCountDown(true)
            .setContentIntent(open).setDeleteIntent(dismiss)
            .addAction(0, language.text("خاموش کردن شمارش معکوس"), dismiss)
            .setOngoing(false).setAutoCancel(false).setOnlyAlertOnce(true).setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .apply {
                // Avoid an expired timer if Android delays an inexact rollover alarm.
                if (Build.VERSION.SDK_INT >= 26) setTimeoutAfter((time - System.currentTimeMillis()).coerceAtLeast(1L))
            }.build()
        try {
            notifications.notify(ID, notification)
        } catch (_: SecurityException) { return }
        try {
            if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, refresh)
            } else {
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, refresh)
            }
        } catch (_: SecurityException) {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, refresh)
        }
    }

    private fun pending(action: String, request: Int) = PendingIntent.getBroadcast(
        context, request, Intent(context, PrayerCountdownReceiver::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    companion object {
        private const val CHANNEL = "next_prayer_countdown"
        private const val ID = 6400
        const val ACTION_REFRESH = "ir.adhkar.app.COUNTDOWN_REFRESH"
        const val ACTION_DISMISS = "ir.adhkar.app.COUNTDOWN_DISMISS"

        fun areNotificationsAllowed(context: Context): Boolean {
            if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            return Build.VERSION.SDK_INT < 26 ||
                manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE
        }
    }
}

class PrayerCountdownReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            PrayerCountdownNotification.ACTION_DISMISS -> {
                PreferenceRepository(context).setPrayerCountdownEnabled(false)
                PrayerCountdownNotification(context).refresh()
            }
            PrayerCountdownNotification.ACTION_REFRESH -> PrayerCountdownNotification(context).refresh()
        }
    }
}
