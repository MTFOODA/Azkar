package com.azkar.azkar

import android.app.PendingIntent
import android.app.AlarmManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.widget.RemoteViews
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone
import java.text.NumberFormat

class PrayerWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, render(context, it)) }
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        manager.updateAppWidget(id, render(context, id))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action in setOf(Intent.ACTION_DATE_CHANGED, Intent.ACTION_TIME_CHANGED,
                Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_BOOT_COMPLETED,
                Intent.ACTION_MY_PACKAGE_REPLACED, REFRESH)) refreshAll(context)
    }

    override fun onDisabled(context: Context) {
        refreshAll(context)
    }

    companion object {
        const val STORE = "azkar_prayer_widget"
        const val OPEN_PRAYER = "com.azkar.azkar.OPEN_PRAYER"
        private const val REFRESH = "com.azkar.azkar.REFRESH_PRAYER_WIDGET"
        private val prayers = listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha")
        private val labels = listOf("الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء")
        private val fields = listOf(R.id.widget_fajr, R.id.widget_sunrise, R.id.widget_dhuhr,
            R.id.widget_asr, R.id.widget_maghrib, R.id.widget_isha)

        fun refreshAll(context: Context) {
            RamadanSky.cancel(context)
            FeatureLauncherWidgetProvider.refreshAll(context, "ramadan")
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, PrayerWidgetProvider::class.java))
            if (ids.isEmpty()) {
                (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(tickIntent(context))
                return
            }
            ids.forEach { manager.updateAppWidget(it, render(context, it)) }
        }

        private fun tickIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context, 902, Intent(context, PrayerWidgetProvider::class.java).setAction(REFRESH),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        private fun scheduleRefresh(context: Context, now: Long, nextPrayer: Long, zone: TimeZone) {
            val midnight = Calendar.getInstance(zone).apply {
                timeInMillis = now
                add(Calendar.DAY_OF_MONTH, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val triggerAt = minOf(nextPrayer, midnight)
            val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val tick = tickIntent(context)
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || manager.canScheduleExactAlarms()) {
                manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, tick)
            } else {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, tick)
            }
        }

        /** تعرض المعاينة نفس مواقيت النسخة من دون إعادة جدولة المنبه. */
        fun render(context: Context, id: Int, preview: JSONObject? = null): RemoteViews {
            val config = preview ?: FeatureLauncherWidgetProvider.instanceConfig(context,id)
            val bg = if(config.length()==0) 0xff102a23.toInt() else FeatureLauncherWidgetProvider.background(context,config)
            val sky = if(config.optBoolean("autoSky", true)) RamadanSky.frame(context,preview == null) else null
            val dark = sky != null || android.graphics.Color.luminance(bg)<.35
            val fg = if(dark) 0xfff3f4f6.toInt() else 0xff102a23.toInt()
            val language = if(config.optString("numerals")=="latin") Locale.US else Locale("ar")
            val views = RemoteViews(context.packageName, R.layout.prayer_widget_artistic)
            val size = WidgetTypography.bounds(context,id,config,prayer=true)
            views.setImageViewBitmap(R.id.prayer_widget_surface, RemembranceCardRenderer.surface(context, size,bg,sky))
            views.setInt(R.id.prayer_widget_surface,"setImageAlpha",config.optInt("backgroundAlpha",255))
            views.setTextColor(R.id.widget_clock,fg)
            views.setViewVisibility(R.id.prayer_times_row,if(config.optBoolean("hideSecondary")) android.view.View.GONE else android.view.View.VISIBLE)
            val density = context.resources.displayMetrics.density
            val inset = (size.width * .055f).coerceIn(10f, 32f)
            val px = (inset * density).toInt()
            views.setViewPadding(R.id.prayer_widget_content,px,(3*density).toInt(),px,(3*density).toInt())
            val type = WidgetTypography(context,config)
            val width = size.width - inset * 2
            val half = (size.height-9f) / 2
            val header = if (config.optBoolean("hideSecondary")) half*2 else half
            type.size(views,R.id.widget_clock,type.fit("00:00",width*.29f,header,42f,1,true,15f))
            val accent=if(dark) 0xffffde98.toInt() else 0xff87521a.toInt()
            fun label(id:Int, value:String) {
                val text = FeatureLauncherWidgetProvider.formatDigits(value,config.optString("numerals","arabic"))
                when(id) {
                    R.id.widget_gregorian,R.id.widget_hijri ->
                        type.label(views,id,text,width*.26f-5,header/2,16f,fg,1,false,8f)
                    R.id.widget_next -> type.label(views,id,text,width*.34f,header,18f,accent,2,true,9f)
                    else -> type.label(views,id,text,(width-4)/6,half,19f,fg,2,true,9f)
                }
            }
            val open = Intent(context, MainActivity::class.java).apply {
                action = OPEN_PRAYER
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            views.setOnClickPendingIntent(R.id.widget_root, PendingIntent.getActivity(
                context, 901, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            ))
            label(R.id.widget_next, "حدّد موقع\nالصلاة")
            label(R.id.widget_gregorian, SimpleDateFormat("d/M/yyyy", language).format(Date()) + " م")
            label(R.id.widget_hijri, "— هـ")
            fields.forEachIndexed { index, field ->
                label(field, "${labels[index]}\n—")
            }
            try {
                val stored = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
                    .getString("calendar", null) ?: return views
                val calendar = JSONObject(stored)
                if (calendar.getInt("version") != 1) return views
                val zone = TimeZone.getTimeZone(calendar.getString("timezone"))
                views.setString(R.id.widget_clock, "setTimeZone", zone.id)
                val now = System.currentTimeMillis()
                val dateFormat = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = zone }
                val timeFormat = SimpleDateFormat("HH:mm", language).apply { timeZone = zone }
                val today = dateFormat.format(Date(now))
                val days = calendar.getJSONArray("days")
                var todayTimes: JSONObject? = null
                var hijri: JSONObject? = null
                var nextTime = Long.MAX_VALUE
                var nextName: String? = null
                for (i in 0 until days.length()) {
                    val day = days.getJSONObject(i)
                    val times = day.getJSONObject("times")
                    if (day.getString("date") == today) {
                        todayTimes = times
                        hijri = day.optJSONObject("hijri")
                    }
                    prayers.forEachIndexed { index, prayer ->
                        val time = times.getLong(prayer)
                        if (prayer != "sunrise" && time > now && time < nextTime) {
                            nextTime = time
                            nextName = labels[index]
                        }
                    }
                }
                val gregorianLabel = SimpleDateFormat("d/M/yyyy", language).apply { timeZone = zone }.format(Date(now))
                val digits = NumberFormat.getIntegerInstance(language).apply { isGroupingUsed = false }
                val hijriLabel = hijri?.let {
                    "${digits.format(it.getInt("day"))}/${digits.format(it.getInt("month"))}/${digits.format(it.getInt("year"))} هـ"
                } ?: "— هـ"
                label(R.id.widget_gregorian, "$gregorianLabel م")
                label(R.id.widget_hijri, hijriLabel)
                if (todayTimes == null) {
                    label(R.id.widget_next, "افتح «ذكر و صدقة» لتحديث مواقيت اليوم")
                    return views
                }
                // Sunrise is an astronomical event, not an obligatory prayer.
                val obligatory = prayers.indices.filter { prayers[it] != "sunrise" }
                val current = obligatory.lastOrNull { todayTimes.getLong(prayers[it]) <= now } ?: obligatory.last()
                val upcoming = obligatory[(obligatory.indexOf(current)+1)%obligatory.size]
                fields.forEachIndexed { index, field ->
                    val status = when(index) { current -> "الحالية"; upcoming -> "القادمة"; else -> "" }
                    val color = when(index) { current -> 0xff146454.toInt(); upcoming -> 0xffffd590.toInt(); else -> 0 }
                    val ink = when(index) { current -> -1; upcoming -> 0xff38250c.toInt(); else -> fg }
                    val time = FeatureLauncherWidgetProvider.formatDigits(timeFormat.format(Date(todayTimes.getLong(prayers[index]))),config.optString("numerals","arabic"))
                    type.label(views,field,"${labels[index]}\n$time",(width-4)/6,half,18f,ink,2,true,9f,color)
                    views.setContentDescription(field,"$status ${labels[index]} $time")
                }
                label(R.id.widget_next, if (nextName != null)
                    "القادمة: $nextName\n${timeFormat.format(Date(nextTime))}"
                    else "افتح «ذكر و صدقة» لتحديث الصلاة القادمة")
                if(preview==null) scheduleRefresh(context, now, nextTime, zone)
            } catch (_: Exception) {
                label(R.id.widget_next, "افتح «ذكر و صدقة» لتحديث المواقيت")
            }
            return views
        }
    }
}
