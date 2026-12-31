package com.example.data.repository

import android.content.Context
import org.json.JSONObject
import com.example.data.repository.ChecklistDate as LocalDate
import java.util.UUID

data class ChecklistTask(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val description: String = "",
    val repeat: String = "none",
    val startDate: String = LocalDate.now().toString(),
    val completedPeriod: String = ""
) {
    fun period(date: LocalDate = LocalDate.now()): String {
        val start = LocalDate.parse(startDate)
        return when (repeat) {
            "daily" -> date.toString()
            "weekly" -> "week:${start.daysUntil(date).coerceAtLeast(0) / 7}"
            "monthly" -> {
                var months = start.monthsUntil(date)
                if (date < start.plusMonths(months)) months--
                "month:${months.coerceAtLeast(0)}"
            }
            else -> "once"
        }
    }
    fun completed(date: LocalDate = LocalDate.now()) = completedPeriod == period(date)
}

/** One preference per task lets the existing account sync merge independent edits. */
class ChecklistTaskRepository(context: Context) {
    private val prefs = context.getSharedPreferences("nour_adhkar_prefs", Context.MODE_PRIVATE)
    fun all(): List<ChecklistTask> = prefs.all.keys.filter { it.startsWith("checklist_task_") }.mapNotNull { key ->
        runCatching {
            val json = JSONObject(prefs.getString(key, "{}").orEmpty())
            if (json.optBoolean("deleted")) null else ChecklistTask(
                id = key.removePrefix("checklist_task_"), title = json.getString("title"),
                description = json.optString("description"), repeat = json.optString("repeat", "none"),
                startDate = json.getString("startDate"), completedPeriod = json.optString("completedPeriod")
            )
        }.getOrNull()
    }.sortedBy { it.id }
    fun save(task: ChecklistTask) {
        require(task.title.isNotBlank() && task.title.length <= 200 && task.description.length <= 5000)
        require(task.repeat in listOf("none", "daily", "weekly", "monthly"))
        LocalDate.parse(task.startDate)
        prefs.edit().putString("checklist_task_${task.id}", JSONObject()
            .put("title", task.title.trim()).put("description", task.description.trim())
            .put("repeat", task.repeat).put("startDate", task.startDate)
            .put("completedPeriod", task.completedPeriod).toString()).apply()
    }
    fun delete(id: String) {
        prefs.edit().putString("checklist_task_$id", JSONObject().put("deleted", true).toString()).apply()
    }
}
