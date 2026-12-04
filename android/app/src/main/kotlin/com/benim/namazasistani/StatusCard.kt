package com.benim.namazasistani

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * Bildirim panelinde sürekli duran vakit kartı: logo, sonraki vakte canlı
 * geri sayım, hicri tarih (varsa kandil/bayram) ve ilaç saati.
 * Veri ana ekran widget'ıyla aynıdır (PrayerWidget kaydeder); kapatma
 * uygulama ayarlarından yapılır.
 */
object StatusCard {
    private const val CHANNEL = "vakit_karti"
    const val ID = 4242
    private const val MED_WINDOW = 60 * 60 * 1000L

    fun update(ctx: Context, data: JSONObject?, now: Long) {
        val nm = ctx.getSystemService(NotificationManager::class.java) ?: return
        if (data == null || !data.optBoolean("card", false)) {
            nm.cancel(ID)
            return
        }
        if (Build.VERSION.SDK_INT >= 33 &&
            ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return
        val labels = data.optJSONObject("labels")
        fun label(k: String, def: String) = labels?.optString(k)?.takeIf { it.isNotEmpty() } ?: def

        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL, label("card", "Vakit kartı"), NotificationManager.IMPORTANCE_LOW).apply {
                    setShowBadge(false)
                    setSound(null, null)
                    enableVibration(false)
                },
            )
        }

        // Sonraki vakit
        var next: JSONObject? = null
        data.optJSONArray("prayers")?.let { a ->
            for (i in 0 until a.length()) {
                val p = a.getJSONObject(i)
                if (p.getLong("t") > now) { next = p; break }
            }
        }
        // Bugünün hicri tarihi
        var hijri = ""
        data.optJSONArray("hijri")?.let { a ->
            for (i in 0 until a.length()) {
                val h = a.getJSONObject(i)
                if (h.getLong("t") <= now) hijri = h.optString("text") else break
            }
        }
        // İlaç: vakti geldiyse (1 saat) "İlaç vakti!", değilse sıradaki
        var med = ""
        data.optJSONArray("meds")?.let { a ->
            var upcoming: JSONObject? = null
            for (i in 0 until a.length()) {
                val m = a.getJSONObject(i)
                val t = m.getLong("t")
                if (t <= now && now < t + MED_WINDOW) {
                    med = "💊 ${label("medDue", "!")} ${m.optString("name")} • ${m.optString("hm")}"
                } else if (t > now && upcoming == null) upcoming = m
            }
            if (med.isEmpty() && upcoming != null) {
                med = "💊 ${label("med", "")}: ${upcoming!!.optString("name")} • ${upcoming!!.optString("hm")}"
            }
        }

        val small = RemoteViews(ctx.packageName, R.layout.notif_card)
        val big = RemoteViews(ctx.packageName, R.layout.notif_card_big)
        for (v in listOf(small, big)) {
            val n = next
            if (n != null) {
                v.setTextViewText(R.id.n_until, n.optString("until"))
                v.setViewVisibility(R.id.n_count, View.VISIBLE)
                v.setChronometer(R.id.n_count, SystemClock.elapsedRealtime() + (n.getLong("t") - now), null, true)
                v.setChronometerCountDown(R.id.n_count, true)
            } else {
                v.setTextViewText(R.id.n_until, label("app", "Sesli İmam"))
                v.setViewVisibility(R.id.n_count, View.GONE)
            }
        }
        small.setTextViewText(R.id.n_line, listOf(hijri, med).filter { it.isNotEmpty() }.joinToString("  •  "))
        val place = data.optString("place").takeIf { it.isNotEmpty() && it != "null" }
        val at = next?.let { label("at", "{0}").replace("{0}", it.optString("hm")) } ?: label("open", "")
        big.setTextViewText(R.id.n_at, listOfNotNull(place, at).joinToString(" • "))
        big.setTextViewText(R.id.n_hijri, hijri)
        big.setViewVisibility(R.id.n_hijri, if (hijri.isEmpty()) View.GONE else View.VISIBLE)
        big.setTextViewText(R.id.n_med, med)
        big.setViewVisibility(R.id.n_med, if (med.isEmpty()) View.GONE else View.VISIBLE)

        val open = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, CHANNEL)
        else @Suppress("DEPRECATION") Notification.Builder(ctx).setPriority(Notification.PRIORITY_LOW)
        b.setSmallIcon(R.drawable.ic_stat_guide)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setLocalOnly(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_STATUS)
            .setStyle(Notification.DecoratedCustomViewStyle())
            .setCustomContentView(small)
            .setCustomBigContentView(big)
        if (open != null) {
            b.setContentIntent(
                PendingIntent.getActivity(ctx, 7303, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT),
            )
        }
        try {
            nm.notify(ID, b.build())
        } catch (_: Exception) {
            // izin yoksa ya da sistem reddederse sessizce geç
        }
    }
}

/** Telefon yeniden açılınca / uygulama güncellenince kartı ve widget'ı geri getirir. */
class StatusBootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        PrayerWidget.refreshAll(ctx)
    }
}
