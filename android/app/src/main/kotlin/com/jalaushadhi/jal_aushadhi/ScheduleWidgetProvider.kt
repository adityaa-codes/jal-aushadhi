package com.jalaushadhi.jal_aushadhi

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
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
                val launchIntent = WidgetIntentFactory.createLaunchPendingIntent(
                    context,
                    WidgetIntentFactory.REQ_SCHEDULE_ROOT,
                    "jalaushadhi://open_dashboard"
                )
                setOnClickPendingIntent(R.id.schedule_widget_root, launchIntent)

                // 2. Read headers
                val dateStr = widgetData.getString("schedule_date", "TODAY") ?: "TODAY"
                val summaryStr = widgetData.getString(
                    "schedule_summary",
                    "💧 0/2,900 ml · 💊 0/0 Meds"
                ) ?: "💧 0/2,900 ml · 💊 0/0 Meds"

                setTextViewText(R.id.tv_schedule_date, dateStr)
                setTextViewText(R.id.tv_schedule_summary, summaryStr)

                // 3. Populate rows 1 to 4 with interactive actions and visible statuses
                val count = widgetData.getInt("schedule_count", 0)

                bindRow(this, context, 1, R.id.row_item_1, R.id.tv_item_1_time, R.id.tv_item_1_title, R.id.tv_item_1_sub, R.id.tv_item_1_status, R.id.btn_item_1_action, widgetData, count >= 1)
                bindRow(this, context, 2, R.id.row_item_2, R.id.tv_item_2_time, R.id.tv_item_2_title, R.id.tv_item_2_sub, R.id.tv_item_2_status, R.id.btn_item_2_action, widgetData, count >= 2)
                bindRow(this, context, 3, R.id.row_item_3, R.id.tv_item_3_time, R.id.tv_item_3_title, R.id.tv_item_3_sub, R.id.tv_item_3_status, R.id.btn_item_3_action, widgetData, count >= 3)
                bindRow(this, context, 4, R.id.row_item_4, R.id.tv_item_4_time, R.id.tv_item_4_title, R.id.tv_item_4_sub, R.id.tv_item_4_status, R.id.btn_item_4_action, widgetData, count >= 4)

                // 4. Quick Action Buttons at the bottom
                val waterQuickIntent = WidgetIntentFactory.createBackgroundPendingIntent(
                    context,
                    WidgetIntentFactory.REQ_SCHEDULE_DRINK,
                    "jalaushadhi://log_water?amount=250"
                )
                setOnClickPendingIntent(R.id.btn_schedule_drink, waterQuickIntent)

                val openDayIntent = WidgetIntentFactory.createLaunchPendingIntent(
                    context,
                    WidgetIntentFactory.REQ_SCHEDULE_OPEN,
                    "jalaushadhi://open_dashboard"
                )
                setOnClickPendingIntent(R.id.btn_schedule_open, openDayIntent)
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
        WidgetIntentFactory.scheduleMidnightRefresh(context)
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

        // Row click opens the schedule dashboard with a per-row requestCode
        val rowIntent = WidgetIntentFactory.createLaunchPendingIntent(
            context,
            WidgetIntentFactory.scheduleRowLaunchRequestCode(index),
            "jalaushadhi://open_dashboard"
        )
        views.setOnClickPendingIntent(rowId, rowIntent)

        // Keep status badge visible alongside actionable rows so OVERDUE/SKIPPED/SNOOZED stay readable
        if (status.isNotEmpty()) {
            views.setViewVisibility(statusId, View.VISIBLE)
            views.setTextViewText(statusId, status)
            val statusColor = when {
                isDone && type == "med" -> Color.parseColor("#91A896")
                isDone && type == "water" -> Color.parseColor("#7FA4C2")
                status == "OVERDUE" || status == "MISSED" -> Color.parseColor("#E07D86")
                status == "SNOOZED" || status == "CATCH-UP" -> Color.parseColor("#C48A54")
                status == "SKIPPED" || type == "pause" -> Color.parseColor("#969696")
                else -> Color.parseColor("#ADADAD")
            }
            views.setTextColor(statusId, statusColor)
        } else {
            views.setViewVisibility(statusId, View.GONE)
        }

        if (!isDone && actionUri.isNotEmpty() && actionLabel.isNotEmpty()) {
            views.setViewVisibility(actionBtnId, View.VISIBLE)
            views.setTextViewText(actionBtnId, actionLabel)

            val btnTextColor = if (type == "med") {
                Color.parseColor("#91A896")
            } else {
                Color.parseColor("#7FA4C2")
            }
            views.setTextColor(actionBtnId, btnTextColor)

            val actionIntent = WidgetIntentFactory.createBackgroundPendingIntent(
                context,
                WidgetIntentFactory.scheduleRowActionRequestCode(index),
                actionUri
            )
            views.setOnClickPendingIntent(actionBtnId, actionIntent)
        } else {
            views.setViewVisibility(actionBtnId, View.GONE)
        }
    }
}
