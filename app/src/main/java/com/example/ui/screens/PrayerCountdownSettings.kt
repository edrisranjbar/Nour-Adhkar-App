package com.example.ui.screens

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.example.prayer.AdhanScheduler
import com.example.prayer.PrayerCountdownNotification
import com.example.ui.language.LocalizedText as Text
import com.example.ui.viewmodel.AdhkarViewModel

@Composable
fun PrayerCountdownSettings(viewModel: AdhkarViewModel) {
    val enabled by viewModel.prayerCountdownEnabled.collectAsState()
    val location by viewModel.prayerSettings.collectAsState()
    val context = LocalContext.current
    val owner = LocalLifecycleOwner.current
    var allowed by remember { mutableStateOf(PrayerCountdownNotification.areNotificationsAllowed(context)) }
    var exact by remember { mutableStateOf(AdhanScheduler(context).hasAlarmPermission()) }
    DisposableEffect(owner, context) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                viewModel.refreshPrayerCountdownPreference()
                allowed = PrayerCountdownNotification.areNotificationsAllowed(context)
                exact = AdhanScheduler(context).hasAlarmPermission()
                PrayerCountdownNotification(context).refresh()
            }
        }
        owner.lifecycle.addObserver(observer)
        onDispose { owner.lifecycle.removeObserver(observer) }
    }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(
            modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp).toggleable(
                value = enabled, role = Role.Switch, onValueChange = viewModel::setPrayerCountdownEnabled
            ), verticalAlignment = Alignment.CenterVertically
        ) {
            Text("نمایش شمارش معکوس نماز بعدی", modifier = Modifier.weight(1f))
            Switch(checked = enabled, onCheckedChange = null)
        }
        Text("با بستن اعلان، شمارش معکوس خاموش می‌شود؛ از همین‌جا می‌توانید دوباره روشنش کنید.",
            style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        if (enabled) {
            if (!location.isValid()) Text("موقعیت را در پایین همین صفحه انتخاب کنید.", style = MaterialTheme.typography.bodySmall)
            if (!allowed) TextButton(onClick = {
                context.startActivity(if (Build.VERSION.SDK_INT >= 26)
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${context.packageName}")))
            }) { Text("اجازه نمایش اعلان اذان") }
            if (!exact && Build.VERSION.SDK_INT >= 31) {
                Text("برای تغییر به‌موقع شمارش معکوس در پس‌زمینه، اجازهٔ هشدار دقیق را فعال کنید.", style = MaterialTheme.typography.bodySmall)
                TextButton(onClick = {
                    context.startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${context.packageName}")))
                }) { Text("اجازه پخش در وقت دقیق نماز") }
            }
        }
    }
}
