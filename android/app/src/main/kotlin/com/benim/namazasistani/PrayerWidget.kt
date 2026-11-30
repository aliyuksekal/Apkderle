package com.benim.namazasistani

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * Ana ekran widget'ı: sonraki vakte canlı geri sayım, zikir sayacı ve
 * ilaç hatırlatması. Veriyi uygulama (Dart) "widgetUpdate" ile yazar;
 * widget, uygulama kapalıyken de bir sonraki vakte kendisi geçer.
 */
class PrayerWidget : AppWidgetProvider() {

    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        render(ctx, mgr, ids)
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        super.onReceive(ctx, intent)
        if (intent.action == ACTION_TICK) refreshAll(ctx)
    }

    override fun onDisabled(ctx: Context) {
        (ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(tickIntent(ctx))
    }

    companion object {
        private const val PREFS = "home_widget"
        private const val KEY = "data"
        private const val ACTION_TICK = "com.benim.namazasistani.WIDGET_TICK"
        private const val MED_WINDOW = 60 * 60 * 1000L // ilaç vakti 1 saat "şimdi" sayılır

        fun save(ctx: Context, json: String) {
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, json).apply()
            refreshAll(ctx)
        }

        fun refreshAll(ctx: Context) {
            val mgr = AppWidgetManager.getInstance(ctx)
            val ids = mgr.getAppWidgetIds(ComponentName(ctx, PrayerWidget::class.java))
            if (ids.isNotEmpty()) render(ctx, mgr, ids)
        }

        private fun tickIntent(ctx: Context): PendingIntent = PendingIntent.getBroadcast(
            ctx, 7301,
            Intent(ctx, PrayerWidget::class.java).setAction(ACTION_TICK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        private fun render(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
            val raw = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
            val data = try { if (raw == null) null else JSONObject(raw) } catch (_: Exception) { null }
            val now = System.currentTimeMillis()
            val v = RemoteViews(ctx.packageName, R.layout.widget_prayer)
            val labels = data?.optJSONObject("labels")
            fun label(k: String, def: String) = labels?.optString(k)?.takeIf { it.isNotEmpty() } ?: def

            // Dokununca uygulama açılır.
            val open = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
            if (open != null) {
                v.setOnClickPendingIntent(
                    R.id.w_root,
                    PendingIntent.getActivity(ctx, 7300, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT),
                )
            }

            var nextWake = Long.MAX_VALUE
            // Sonraki vakit
            val prayers = data?.optJSONArray("prayers")
            var next: JSONObject? = null
            if (prayers != null) {
                for (i in 0 until prayers.length()) {
                    val p = prayers.getJSONObject(i)
                    if (p.getLong("t") > now) { next = p; break }
                }
            }
            if (next != null) {
                val t = next.getLong("t")
                v.setTextViewText(R.id.w_until, next.optString("until"))
                v.setTextViewText(R.id.w_at, label("at", "{0}").replace("{0}", next.optString("hm")))
                v.setViewVisibility(R.id.w_count, View.VISIBLE)
                v.setChronometer(R.id.w_count, SystemClock.elapsedRealtime() + (t - now), null, true)
                v.setChronometerCountDown(R.id.w_count, true)
                v.setTextViewText(R.id.w_place, data?.optString("place") ?: "")
                nextWake = t + 1000
            } else {
                v.setTextViewText(R.id.w_until, label("app", "Sesli İmam"))
                v.setTextViewText(R.id.w_at, "")
                v.setViewVisibility(R.id.w_count, View.GONE)
                v.setTextViewText(R.id.w_place, label("open", ""))
            }

            // Zikir
            val z = data?.optJSONObject("zikr")
            if (z != null) {
                v.setTextViewText(
                    R.id.w_zikr,
                    "📿 ${label("zikr", "Zikir")}: ${z.optString("name")}  ${z.optInt("count")} / ${z.optInt("target")}",
                )
                v.setViewVisibility(R.id.w_zikr, View.VISIBLE)
            } else {
                v.setViewVisibility(R.id.w_zikr, View.GONE)
            }

            // İlaç: vakti geldiyse (1 saat boyunca) vurgulu, değilse sıradaki
            val meds = data?.optJSONArray("meds")
            var due: JSONObject? = null
            var upcoming: JSONObject? = null
            if (meds != null) {
                for (i in 0 until meds.length()) {
                    val m = meds.getJSONObject(i)
                    val t = m.getLong("t")
                    if (t <= now && now < t + MED_WINDOW) { due = m }
                    else if (t > now && upcoming == null) upcoming = m
                }
            }
            when {
                due != null -> {
                    v.setTextViewText(R.id.w_med, "💊 ${label("medDue", "!")} ${due.optString("name")} • ${due.optString("hm")}")
                    v.setTextColor(R.id.w_med, 0xFF1F1A00.toInt())
                    v.setInt(R.id.w_med, "setBackgroundResource", R.drawable.widget_chip_due)
                    v.setViewVisibility(R.id.w_med, View.VISIBLE)
                    nextWake = minOf(nextWake, due.getLong("t") + MED_WINDOW)
                }
                upcoming != null -> {
                    v.setTextViewText(R.id.w_med, "💊 ${label("med", "")}: ${upcoming.optString("name")} • ${upcoming.optString("hm")}")
                    v.setTextColor(R.id.w_med, 0xFFFFFFFF.toInt())
                    v.setInt(R.id.w_med, "setBackgroundResource", R.drawable.widget_chip)
                    v.setViewVisibility(R.id.w_med, View.VISIBLE)
                }
                else -> v.setViewVisibility(R.id.w_med, View.GONE)
            }
            if (upcoming != null) nextWake = minOf(nextWake, upcoming.getLong("t") + 1000)

            // Pro tanıtım satırı: dokununca uygulama Pro ekranıyla açılır.
            val promo = data?.optString("promo")?.takeIf { it.isNotEmpty() && it != "null" }
            if (promo != null) {
                v.setTextViewText(R.id.w_promo, promo)
                v.setViewVisibility(R.id.w_promo, View.VISIBLE)
                val pro = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
                    ?.putExtra("open", "premium")
                if (pro != null) {
                    v.setOnClickPendingIntent(
                        R.id.w_promo,
                        PendingIntent.getActivity(ctx, 7302, pro, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT),
                    )
                }
            } else {
                v.setViewVisibility(R.id.w_promo, View.GONE)
            }

            mgr.updateAppWidget(ids, v)

            // Bir sonraki değişim anında kendini yenile (pil dostu, kesin olmayan alarm).
            val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            if (nextWake != Long.MAX_VALUE) {
                am.set(AlarmManager.RTC, nextWake, tickIntent(ctx))
            } else {
                am.cancel(tickIntent(ctx))
            }
        }
    }
}
