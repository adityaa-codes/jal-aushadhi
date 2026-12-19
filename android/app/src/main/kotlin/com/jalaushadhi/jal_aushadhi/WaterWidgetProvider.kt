package com.jalaushadhi.jal_aushadhi

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class WaterWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.water_widget_layout).apply {
                // 1. Root click launches app to water hub
                val launchIntent = WidgetIntentFactory.createLaunchPendingIntent(
                    context,
                    WidgetIntentFactory.REQ_WATER_OPEN,
                    "jalaushadhi://open_water"
                )
                setOnClickPendingIntent(R.id.water_widget_root, launchIntent)

                // 2. Read widget data from SharedPreferences
                val current = widgetData.getString("water_current", "0") ?: "0"
                val target = widgetData.getString("water_target", "2,900") ?: "2,900"
                val percent = widgetData.getInt("water_progress_percent", 0)
                val nextTime = widgetData.getString("water_next_time", "--:--") ?: "--:--"
                val nextAmount = widgetData.getString("water_next_amount", "--") ?: "--"
                val nextLabel = widgetData.getString("water_next_label", "on track") ?: "on track"

                setTextViewText(R.id.tv_water_current, current)
                setTextViewText(R.id.tv_water_target, "$target ml")
                setTextViewText(R.id.tv_water_percent, "$percent%")
                setProgressBar(R.id.pb_water, 100, percent.coerceIn(0, 100), false)
                setTextViewText(R.id.tv_water_next, "Next: $nextTime · $nextAmount ($nextLabel)")

                // 3. Interactive Quick Log Buttons (distinct request codes avoid overwrite)
                val intent250 = WidgetIntentFactory.createBackgroundPendingIntent(
                    context,
                    WidgetIntentFactory.REQ_WATER_250,
                    "jalaushadhi://log_water?amount=250"
                )
                setOnClickPendingIntent(R.id.btn_water_250, intent250)

                val intent500 = WidgetIntentFactory.createBackgroundPendingIntent(
                    context,
                    WidgetIntentFactory.REQ_WATER_500,
                    "jalaushadhi://log_water?amount=500"
                )
                setOnClickPendingIntent(R.id.btn_water_500, intent500)
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
        WidgetIntentFactory.scheduleMidnightRefresh(context)
    }
}
