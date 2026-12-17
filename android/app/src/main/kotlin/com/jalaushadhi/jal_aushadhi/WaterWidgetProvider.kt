package com.jalaushadhi.jal_aushadhi

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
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
                val launchIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("jalaushadhi://open_water")
                )
                setOnClickPendingIntent(R.id.water_widget_root, launchIntent)

                // 2. Read widget data from SharedPreferences
                val current = widgetData.getString("water_current", "0") ?: "0"
                val target = widgetData.getString("water_target", "2,500") ?: "2,500"
                val percent = widgetData.getInt("water_progress_percent", 0)
                val nextTime = widgetData.getString("water_next_time", "--:--") ?: "--:--"
                val nextAmount = widgetData.getString("water_next_amount", "--") ?: "--"
                val nextLabel = widgetData.getString("water_next_label", "on track") ?: "on track"

                setTextViewText(R.id.tv_water_current, current)
                setTextViewText(R.id.tv_water_target, "$target ml")
                setTextViewText(R.id.tv_water_percent, "$percent%")
                setProgressBar(R.id.pb_water, 100, percent.coerceIn(0, 100), false)
                setTextViewText(R.id.tv_water_next, "Next: $nextTime · $nextAmount ($nextLabel)")

                // 3. Interactive Quick Log Buttons
                val intent250 = HomeWidgetBackgroundIntent.getBroadcast(
                    context,
                    Uri.parse("jalaushadhi://log_water?amount=250")
                )
                setOnClickPendingIntent(R.id.btn_water_250, intent250)

                val intent500 = HomeWidgetBackgroundIntent.getBroadcast(
                    context,
                    Uri.parse("jalaushadhi://log_water?amount=500")
                )
                setOnClickPendingIntent(R.id.btn_water_500, intent500)
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
