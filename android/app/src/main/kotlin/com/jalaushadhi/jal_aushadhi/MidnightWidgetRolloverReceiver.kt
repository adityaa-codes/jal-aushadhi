package com.jalaushadhi.jal_aushadhi

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class MidnightWidgetRolloverReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (
            action != WidgetIntentFactory.ACTION_MIDNIGHT_WIDGET_REFRESH &&
            action != Intent.ACTION_DATE_CHANGED &&
            action != Intent.ACTION_TIME_CHANGED &&
            action != Intent.ACTION_TIMEZONE_CHANGED
        ) {
            return
        }

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val todayHeader = SimpleDateFormat("EEE, MMM d", Locale.US)
            .format(Date())
            .uppercase(Locale.US)
        val storedDate = prefs.getString("schedule_date", "") ?: ""

        if (storedDate != todayHeader) {
            val waterTarget = prefs.getString("water_target", "2,900") ?: "2,900"
            prefs.edit().apply {
                putString("water_current", "0")
                putInt("water_progress_percent", 0)
                putString("water_next_time", "--:--")
                putString("water_next_amount", "--")
                putString("water_next_label", "new day")
                putString("schedule_date", todayHeader)
                putString("schedule_summary", "💧 0/$waterTarget ml · 💊 0/0 Meds")
                putInt("schedule_count", 0)
                for (index in 1..4) {
                    putString("schedule_item_${index}_time", "")
                    putString("schedule_item_${index}_title", "")
                    putString("schedule_item_${index}_sub", "")
                    putString("schedule_item_${index}_status", "")
                    putString("schedule_item_${index}_type", "")
                    putBoolean("schedule_item_${index}_is_done", false)
                    putString("schedule_item_${index}_action_label", "")
                    putString("schedule_item_${index}_action_uri", "")
                }
            }.apply()
        }

        val appWidgetManager = AppWidgetManager.getInstance(context)
        broadcastWidgetUpdate(context, appWidgetManager, WaterWidgetProvider::class.java)
        broadcastWidgetUpdate(context, appWidgetManager, ScheduleWidgetProvider::class.java)
        context.sendBroadcast(
            WidgetIntentFactory.createBackgroundIntent(
                context,
                WidgetIntentFactory.URI_REFRESH_WIDGETS
            )
        )
        WidgetIntentFactory.scheduleMidnightRefresh(context)
    }

    private fun broadcastWidgetUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        providerClass: Class<*>
    ) {
        val ids = appWidgetManager.getAppWidgetIds(ComponentName(context, providerClass))
        if (ids.isEmpty()) return
        val updateIntent = Intent(context, providerClass).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        context.sendBroadcast(updateIntent)
    }

    companion object {
        private const val PREFS_NAME = "HomeWidgetPreferences"
    }
}
