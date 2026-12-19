package com.jalaushadhi.jal_aushadhi

import android.app.ActivityOptions
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import es.antonborri.home_widget.HomeWidgetBackgroundReceiver
import java.util.Calendar

internal object WidgetIntentFactory {
    const val ACTION_HOME_WIDGET_LAUNCH = "es.antonborri.home_widget.action.LAUNCH"
    const val ACTION_HOME_WIDGET_BACKGROUND = "es.antonborri.home_widget.action.BACKGROUND"
    const val ACTION_MIDNIGHT_WIDGET_REFRESH =
        "com.jalaushadhi.jal_aushadhi.ACTION_MIDNIGHT_WIDGET_REFRESH"

    const val REQ_WATER_OPEN = 100
    const val REQ_WATER_250 = 101
    const val REQ_WATER_500 = 102

    const val REQ_SCHEDULE_ROOT = 200
    const val REQ_SCHEDULE_DRINK = 201
    const val REQ_SCHEDULE_OPEN = 202

    const val REQ_MIDNIGHT_ROLLOVER = 300

    fun scheduleRowLaunchRequestCode(index: Int): Int = 210 + index
    fun scheduleRowActionRequestCode(index: Int): Int = 220 + index

    fun createLaunchPendingIntent(
        context: Context,
        requestCode: Int,
        uriString: String
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_HOME_WIDGET_LAUNCH
            data = Uri.parse(uriString)
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        if (Build.VERSION.SDK_INT >= 34) {
            val options = ActivityOptions.makeBasic().toBundle()
            return PendingIntent.getActivity(context, requestCode, intent, flags, options)
        }
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }

    const val URI_REFRESH_WIDGETS = "jalaushadhi://refresh_widgets"

    fun createBackgroundIntent(
        context: Context,
        uriString: String
    ): Intent = Intent(context, HomeWidgetBackgroundReceiver::class.java).apply {
        action = ACTION_HOME_WIDGET_BACKGROUND
        data = Uri.parse(uriString)
    }

    fun createBackgroundPendingIntent(
        context: Context,
        requestCode: Int,
        uriString: String
    ): PendingIntent {
        val intent = createBackgroundIntent(context, uriString)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    fun scheduleMidnightRefresh(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val nextMidnight = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 5)
            set(Calendar.MILLISECOND, 0)
        }

        val intent = Intent(context, MidnightWidgetRolloverReceiver::class.java).apply {
            action = ACTION_MIDNIGHT_WIDGET_REFRESH
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            REQ_MIDNIGHT_ROLLOVER,
            intent,
            flags
        )
        try {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC,
                nextMidnight.timeInMillis,
                pendingIntent
            )
        } catch (_: SecurityException) {
            // Non-exact fallback failed silently on restricted device profile.
        }
    }
}
