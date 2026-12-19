package app.findme.findme

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.BitmapFactory
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * The home-screen widget. Dart draws the picture (lib/features/widget); this only shows it and works out the age,
 * which has to keep moving when Dart is not running.
 */
class TrailWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val bitmap = widgetData.getString(KEY_PNG, null)?.let { BitmapFactory.decodeFile(it) }
        val lastFix = widgetData.getLong(KEY_LAST_FIX, 0L)
        val shown = bitmap != null && lastFix > 0L

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.trail_widget)
            views.setOnClickPendingIntent(
                R.id.trail_widget_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
            )
            views.setViewVisibility(R.id.trail_widget_map, if (shown) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.trail_widget_age, if (shown) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.trail_widget_credit, if (shown) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.trail_widget_empty, if (shown) View.GONE else View.VISIBLE)
            tripButton(context, views)
            if (shown) {
                views.setImageViewBitmap(R.id.trail_widget_map, bitmap)
                views.setTextViewText(
                    R.id.trail_widget_age,
                    agoLabel(context, System.currentTimeMillis(), lastFix),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    /** ⏺/⏹: the same as the Quick Settings tile. Only for trip-mode accounts. */
    private fun tripButton(context: Context, views: RemoteViews) {
        if (!TripBridge.tripMode(context)) {
            views.setViewVisibility(R.id.trail_widget_trip, View.GONE)
            return
        }
        val on = TripBridge.onTrip(context)
        views.setViewVisibility(R.id.trail_widget_trip, View.VISIBLE)
        views.setTextViewText(
            R.id.trail_widget_trip,
            if (on) "⏹ ${TripBridge.left(context)}" else context.getString(R.string.widget_start_trip),
        )
        val tap = if (on || TripBridge.ready(context)) {
            PendingIntent.getBroadcast(
                context,
                2,
                Intent(context, TripReceiver::class.java).setAction(TripBridge.ACTION_TOGGLE),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        } else {
            PendingIntent.getActivity(
                context,
                3,
                TripBridge.pickerIntent(context),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
        views.setOnClickPendingIntent(R.id.trail_widget_trip, tap)
    }

    companion object {
        private const val KEY_PNG = "findme.widget.png"
        private const val KEY_LAST_FIX = "findme.widget.lastFix"

        /**
         * Same words (res/values(-vi)/strings.xml, in the phone's language) and rounding as `ago()` in
         * lib/core/time/format.dart.
         */
        fun agoLabel(context: Context, nowMs: Long, thenMs: Long): String {
            val min = Math.round((nowMs - thenMs) / 60000.0)
            if (min < 1) return context.getString(R.string.ago_just_now)
            if (min < 60) return context.getString(R.string.ago_min, min)
            val h = Math.round(min / 60.0)
            if (h < 24) return context.getString(R.string.ago_hours, h)
            val d = Math.round(h / 24.0)
            return context.resources.getQuantityString(R.plurals.ago_days, d.toInt(), d)
        }
    }
}
