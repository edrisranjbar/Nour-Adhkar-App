package com.example.ui.screens

import com.example.ui.language.LocalizedText as Text

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.example.data.repository.ChecklistTask
import com.example.ui.viewmodel.AdhkarViewModel

@Composable
internal fun PersonalChecklist(viewModel: AdhkarViewModel) {
    val tasks by viewModel.personalChecklistTasks.collectAsState()
    var editing by remember { mutableStateOf<ChecklistTask?>(null) }
    var adding by remember { mutableStateOf(false) }
    var today by remember { mutableStateOf(com.example.data.repository.ChecklistDate.now()) }
    LaunchedEffect(Unit) {
        while (true) {
            kotlinx.coroutines.delay(30_000)
            today = com.example.data.repository.ChecklistDate.now()
        }
    }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text("کارهای من", style = MaterialTheme.typography.titleMedium)
            TextButton(onClick = { editing = null; adding = true }) { Text("افزودن کار") }
        }
        Text("بدون تکرار، روزانه، هفتگی یا ماهانه؛ با توضیحات دلخواه", style = MaterialTheme.typography.bodySmall)
        Text("برای ذخیره روی سرور، وارد حساب شوید و همگام‌سازی حساب را انجام دهید.", style = MaterialTheme.typography.bodySmall)
        tasks.forEach { task ->
            Card(Modifier.fillMaxWidth()) {
                Row(Modifier.padding(8.dp)) {
                    Checkbox(checked = task.completed(today), onCheckedChange = { viewModel.completeChecklistTask(task, it) })
                    Column(Modifier.weight(1f)) {
                        TextButton(onClick = { editing = task; adding = true }) { androidx.compose.material3.Text(task.title) }
                        if (task.description.isNotBlank()) androidx.compose.material3.Text(task.description, style = MaterialTheme.typography.bodySmall)
                        Text(when(task.repeat) { "daily" -> "روزانه"; "weekly" -> "هفتگی"; "monthly" -> "ماهانه"; else -> "بدون تکرار" }, style = MaterialTheme.typography.labelSmall)
                    }
                }
            }
        }
    }
    if (adding) {
        var title by remember(editing) { mutableStateOf(editing?.title.orEmpty()) }
        var description by remember(editing) { mutableStateOf(editing?.description.orEmpty()) }
        var repeat by remember(editing) { mutableStateOf(editing?.repeat ?: "none") }
        AlertDialog(onDismissRequest = { adding = false }, title = { Text(if (editing == null) "کار جدید" else "ویرایش کار") }, text = {
            Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(value = title, onValueChange = { title = it.take(200) }, label = { Text("عنوان") }, singleLine = true)
                OutlinedTextField(value = description, onValueChange = { description = it.take(5000) }, label = { Text("توضیحات") }, minLines = 3)
                listOf("none" to "بدون تکرار", "daily" to "روزانه", "weekly" to "هفتگی", "monthly" to "ماهانه").forEach { (key, label) ->
                    Row { RadioButton(selected = repeat == key, onClick = { repeat = key }); TextButton(onClick = { repeat = key }) { Text(label) } }
                }
                Text("تکرار از روز ساخت کار شروع می‌شود. هر دوره یک بار قابل انجام است؛ در ماه کوتاه‌تر، آخرین روز ماه ملاک است.", style = MaterialTheme.typography.bodySmall)
                if (editing != null) TextButton(onClick = { viewModel.deleteChecklistTask(editing!!.id); adding = false }) { Text("حذف کار") }
            }
        }, confirmButton = {
            TextButton(enabled = title.isNotBlank(), onClick = {
                val base = editing ?: ChecklistTask(title = title)
                viewModel.saveChecklistTask(base.copy(title = title, description = description, repeat = repeat,
                    completedPeriod = if (base.repeat == repeat) base.completedPeriod else ""))
                adding = false
            }) { Text("ذخیره") }
        }, dismissButton = { TextButton(onClick = { adding = false }) { Text("انصراف") } })
    }
}
