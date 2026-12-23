package com.nothink.nothink

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

/**
 * Home screen widget with a search bar and the decisions for this time of day.
 * The Dart code decides what to show and when (`widgetSchedule`). This only
 * draws it, so it works while the app is closed.
 */
class AnswersWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { draw(context, manager, it) }
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        draw(context, manager, id)
    }

    companion object {
        const val ACTION_OPEN = "com.nothink.nothink.OPEN"
        const val ACTION_SEARCH = "com.nothink.nothink.SEARCH"
        const val ACTION_VOICE = "com.nothink.nothink.VOICE"
        const val EXTRA_ID = "id"

        private const val DAY_MILLIS = 24 * 60 * 60 * 1000L
        private const val BAR_HEIGHT_DP = 72
        private const val ROW_HEIGHT_DP = 56

        private val rows = listOf(
            Triple(R.id.row1, R.id.prompt1, R.id.answer1),
            Triple(R.id.row2, R.id.prompt2, R.id.answer2),
            Triple(R.id.row3, R.id.prompt3, R.id.answer3),
        )

        private fun prefs(context: Context) = context.getSharedPreferences("widget", Context.MODE_PRIVATE)

        fun save(context: Context, schedule: String) {
            prefs(context).edit().putString("schedule", schedule).apply()
            val manager = AppWidgetManager.getInstance(context)
            manager.getAppWidgetIds(ComponentName(context, AnswersWidget::class.java))
                .forEach { draw(context, manager, it) }
        }

        /** The items for right now. */
        private fun currentItems(context: Context): List<JSONObject> {
            val schedule = JSONArray(prefs(context).getString("schedule", null) ?: "[]")
            if (schedule.length() == 0) return emptyList()
            val entries = (0 until schedule.length()).map { schedule.getJSONObject(it) }

            // The schedule covers two days. After that, its second day repeats
            // until the app is opened again.
            val end = entries.first().getLong("from") + 2 * DAY_MILLIS
            var time = System.currentTimeMillis()
            if (time >= end) time = end - DAY_MILLIS + (time - end) % DAY_MILLIS

            val entry = entries.lastOrNull { it.getLong("from") <= time } ?: entries.first()
            val items = entry.getJSONArray("items")
            return (0 until items.length()).map { items.getJSONObject(it) }
        }

        private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.answers_widget)
            views.setOnClickPendingIntent(R.id.search, launch(context, ACTION_SEARCH))
            views.setOnClickPendingIntent(R.id.voice, launch(context, ACTION_VOICE))

            val height = manager.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
            val fits = if (height == 0) rows.size else ((height - BAR_HEIGHT_DP) / ROW_HEIGHT_DP).coerceIn(0, rows.size)
            val items = currentItems(context).take(fits)

            rows.forEachIndexed { index, (row, prompt, answer) ->
                val item = items.getOrNull(index)
                views.setViewVisibility(row, if (item == null) View.GONE else View.VISIBLE)
                if (item != null) {
                    views.setTextViewText(prompt, item.getString("prompt"))
                    views.setTextViewText(answer, item.getString("answer"))
                    views.setOnClickPendingIntent(row, launch(context, ACTION_OPEN, item.getString("id")))
                }
            }
            views.setViewVisibility(R.id.empty, if (items.isEmpty() && fits > 0) View.VISIBLE else View.GONE)
            manager.updateAppWidget(id, views)
        }

        private fun launch(context: Context, action: String, itemId: String? = null): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .setAction(action)
                // Extras don't tell pending intents apart, but the address does.
                .setData(itemId?.let { Uri.fromParts("nothink", it, null) })
                .putExtra(EXTRA_ID, itemId)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return PendingIntent.getActivity(
                context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}
