package com.example.widget

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import com.example.R
import com.example.data.model.DailyChecklistData
import com.example.data.model.DailyChecklistEntry
import com.example.data.repository.PreferenceRepository

class ChecklistWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = ChecklistWidgetFactory(applicationContext)
}

private class ChecklistWidgetFactory(private val context: Context) : RemoteViewsService.RemoteViewsFactory {
    private var completedIds: Set<String> = emptySet()
    private var items: List<DailyChecklistEntry> = emptyList()

    override fun onCreate() = reload()
    override fun onDataSetChanged() = reload()
    override fun onDestroy() = Unit
    override fun getCount(): Int = items.size

    override fun getViewAt(position: Int): RemoteViews? {
        val item = items.getOrNull(position) ?: return null
        val completed = item.id in completedIds
        return RemoteViews(context.packageName, R.layout.widget_checklist_item).apply {
            applyWidgetDirection(context, R.id.widget_item_root)
            setTextViewText(R.id.widget_item_title, if (item.id.startsWith("personal_")) item.title else WidgetTypography.vazirmatn(context, item.title))
            setImageViewResource(
                R.id.widget_item_status,
                if (completed) R.drawable.ic_widget_checked else R.drawable.ic_widget_unchecked
            )
            setInt(
                R.id.widget_item_title,
                "setTextColor",
                context.getColor(if (completed) R.color.widget_text_completed else R.color.widget_text_primary)
            )
            val toggle = Intent().putExtra(ChecklistWidgetProvider.EXTRA_ITEM_ID, item.id)
            setOnClickFillInIntent(R.id.widget_item_root, toggle)
            setOnClickFillInIntent(R.id.widget_item_status, toggle)
            setOnClickFillInIntent(R.id.widget_item_title, toggle)
        }
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1
    override fun getItemId(position: Int): Long = items.getOrNull(position)?.id?.hashCode()?.toLong() ?: position.toLong()
    override fun hasStableIds(): Boolean = true

    private fun reload() {
        val personal = com.example.data.repository.ChecklistTaskRepository(context).all()
        completedIds = PreferenceRepository(context).getDailyChecklistCompletedIds().filterNot { it.startsWith("personal_") }.toSet() +
            personal.filter { it.completed() }.map { "personal_${it.id}" }
        items = (DailyChecklistData.items + personal.map { DailyChecklistEntry("personal_${it.id}", it.title) }).sortedBy { it.id in completedIds }
    }
}
