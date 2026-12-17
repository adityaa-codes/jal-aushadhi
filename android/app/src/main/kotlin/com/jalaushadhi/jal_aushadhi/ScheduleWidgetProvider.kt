package com.jalaushadhi.jal_aushadhi

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class ScheduleWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.schedule_widget_layout).apply {
                // 1. Root click opens the app dashboard
                val launchIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("jalaushadhi://open_dashboard")
                )
                setOnClickPendingIntent(R.id.schedule_widget_root, launchIntent)

                // 2. Read headers
                val dateStr = widgetData.getString("schedule_date", "TODAY") ?: "TODAY"
                val summaryStr = widgetData.getString("schedule_summary", "💧 0/0 ml · 💊 0/0 Meds") ?: "💧 0/0 ml · 💊 0/0 Meds"

                setTextViewText(R.id.tv_schedule_date, dateStr)
                setTextViewText(R.id.tv_schedule_summary, summaryStr)

                // 3. Populate rows 1 to 4 with interactive actions
                val count = widgetData.getInt("schedule_count", 0)

                bindRow(this, context, 1, R.id.row_item_1, R.id.tv_item_1_time, R.id.tv_item_1_title, R.id.tv_item_1_sub, R.id.tv_item_1_status, R.id.btn_item_1_action, widgetData, count >= 1)
                bindRow(this, context, 2, R.id.row_item_2, R.id.tv_item_2_time, R.id.tv_item_2_title, R.id.tv_item_2_sub, R.id.tv_item_2_status, R.id.btn_item_2_action, widgetData, count >= 2)
                bindRow(this, context, 3, R.id.row_item_3, R.id.tv_item_3_time, R.id.tv_item_3_title, R.id.tv_item_3_sub, R.id.tv_item_3_status, R.id.btn_item_3_action, widgetData, count >= 3)
                bindRow(this, context, 4, R.id.row_item_4, R.id.tv_item_4_time, R.id.tv_item_4_title, R.id.tv_item_4_sub, R.id.tv_item_4_status, R.id.btn_item_4_action, widgetData, count >= 4)

                // 4. Quick Action Buttons at the bottom
                val waterQuickIntent = HomeWidgetBackgroundIntent.getBroadcast(
                    context,
                    Uri.parse("jalaushadhi://log_water?amount=250")
                )
                setOnClickPendingIntent(R.id.btn_schedule_drink, waterQuickIntent)

                val openDayIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("jalaushadhi://open_dashboard")
                )
                setOnClickPendingIntent(R.id.btn_schedule_open, openDayIntent)
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    private fun bindRow(
        views: RemoteViews,
        context: Context,
        index: Int,
        rowId: Int,
        timeId: Int,
        titleId: Int,
        subId: Int,
        statusId: Int,
        actionBtnId: Int,
        data: SharedPreferences,
        visible: Boolean
    ) {
        if (!visible) {
            views.setViewVisibility(rowId, View.GONE)
            return
        }

        val time = data.getString("schedule_item_${index}_time", "") ?: ""
        val title = data.getString("schedule_item_${index}_title", "") ?: ""
        val sub = data.getString("schedule_item_${index}_sub", "") ?: ""
        val status = data.getString("schedule_item_${index}_status", "") ?: ""
        val type = data.getString("schedule_item_${index}_type", "") ?: ""
        val isDone = data.getBoolean("schedule_item_${index}_is_done", false)
        val actionLabel = data.getString("schedule_item_${index}_action_label", "") ?: ""
        val actionUri = data.getString("schedule_item_${index}_action_uri", "") ?: ""

        if (time.isEmpty() && title.isEmpty()) {
            views.setViewVisibility(rowId, View.GONE)
            return
        }

        views.setViewVisibility(rowId, View.VISIBLE)
        views.setTextViewText(timeId, time)
        views.setTextViewText(titleId, title)
        views.setTextViewText(subId, sub)

        // Row click opens the schedule dashboard
        val rowIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("jalaushadhi://open_dashboard")
        )
        views.setOnClickPendingIntent(rowId, rowIntent)

        // If actionable (not done and has action URI) -> show action button
        if (!isDone && actionUri.isNotEmpty()) {
            views.setViewVisibility(actionBtnId, View.VISIBLE)
            views.setViewVisibility(statusId, View.GONE)
            views.setTextViewText(actionBtnId, actionLabel)

            val btnTextColor = if (type == "med") Color.parseColor("#34D399") else Color.parseColor("#38BDF8")
            views.setTextColor(actionBtnId, btnTextColor)

            val actionIntent = HomeWidgetBackgroundIntent.getBroadcast(
                context,
                Uri.parse(actionUri)
            )
            views.setOnClickPendingIntent(actionBtnId, actionIntent)
        } else {
            // Not actionable or already completed -> show status badge
            views.setViewVisibility(actionBtnId, View.GONE)
            views.setViewVisibility(statusId, View.VISIBLE)
            views.setTextViewText(statusId, status)

            val statusColor = when {
                isDone && type == "med" -> Color.parseColor("#34D399")
                isDone && type == "water" -> Color.parseColor("#38BDF8")
                status == "OVERDUE" -> Color.parseColor("#F87171")
                type == "pause" -> Color.parseColor("#64748B")
                else -> Color.parseColor("#94A3B8")
            }
            views.setTextColor(statusId, statusColor)
        }
    }
}
