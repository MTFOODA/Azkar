package com.azkar.azkar

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.util.TypedValue
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import org.json.JSONArray

import android.os.Bundle
import android.widget.RemoteViews
import org.json.JSONObject


/** Shared renderer for the five feature-specific Azkar launcher widgets. */
abstract class FeatureLauncherWidgetProvider : AppWidgetProvider() {
    abstract val featureKey: String
    abstract val defaultTitle: String
    abstract val defaultRoute: String

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, render(context, it)) }
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        manager.updateAppWidget(id, render(context, id))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == RamadanSky.REFRESH) {
            PrayerWidgetProvider.refreshAll(context)
            return
        }
        if (intent.action == InteractiveWidgets.TAP) {
            InteractiveWidgets.receive(context, featureKey, intent)
        } else if (intent.action in listOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_DATE_CHANGED,
                Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_MY_PACKAGE_REPLACED, RamadanSky.REFRESH, DailyCards.BOUNDARY)) {
            refreshAll(context, featureKey)
        }
    }

    /** لا تنتقل إعدادات النسخة المحذوفة إلى معرّف آخر. */
    override fun onDeleted(context: Context, ids: IntArray) {
        val edit = context.getSharedPreferences(INSTANCE_STORE,0).edit()
        ids.forEach {
            edit.remove("instance:$it")
            if(featureKey==KEY_ADHKAR) DailyCards.cancel(context,it)
        }
        edit.apply()
    }

    override fun onDisabled(context: Context) {
        if (featureKey == KEY_RAMADAN) PrayerWidgetProvider.refreshAll(context)
    }

    /** تستخدم المعاينة نفس المقاس والبيانات دون تغيير إجراءات النسخة المثبتة. */
    fun render(context: Context, widgetId: Int, preview: JSONObject? = null): RemoteViews {
        if(featureKey != KEY_RAMADAN) return InteractiveWidgets.render(context,widgetId,this,preview)
        val views = RemoteViews(context.packageName, R.layout.feature_launcher_widget)
        val snapshot = readSnapshot(context, featureKey)
        val config = preview ?: instanceConfig(context, widgetId)
        val dims = WidgetTypography.bounds(context, widgetId, config)
        val compact = config.optString("size") == "compact" || dims.width < 190 || dims.height < 105
        val expanded = config.optString("size") == "expanded" && !compact
        val sky = if (featureKey == KEY_RAMADAN && config.optBoolean("autoSky", true)) RamadanSky.frame(context,preview == null) else null
        val bg = background(context,config)
        val dark = sky != null || Color.luminance(bg) < .35
        val fg = if (dark) 0xfff3f4f6.toInt() else 0xff102a23.toInt()
        views.setImageViewBitmap(R.id.feature_background,RemembranceCardRenderer.surface(context,dims,bg,sky))
        views.setInt(R.id.feature_background,"setImageAlpha",surfaceAlpha(config))
        val type = WidgetTypography(context, config)
        val numbers = config.optString("numerals","arabic")
        var primary = snapshot?.optString("primary") ?: "افتح «ذكر و صدقة» لعرض البيانات"
        var secondary = snapshot?.optString("secondary") ?: ""
        val details = snapshot?.optJSONObject("details")
        var countdown = 0L
        val now = System.currentTimeMillis()
        if(details != null) {
            val days = details.getJSONArray("days")
            val fmt = SimpleDateFormat("HH:mm",Locale.US).apply { timeZone=TimeZone.getTimeZone(details.getString("timezone")) }
            primary = "افتح الإمساكية للتحديث"
            secondary = ""
            for(i in 0 until days.length()){
                val day = days.getJSONArray(i)
                val dawn = day.getLong(1)
                val dusk = day.getLong(2)
                if(dusk<=now) continue
                primary = "الفجر ${fmt.format(Date(dawn))} · المغرب ${fmt.format(Date(dusk))}"
                secondary = "${day.getInt(0)} رمضان"
                if(config.optBoolean("countdown",true)){
                    val seconds = ((if(now<dawn) dawn else dusk)-now)/1000
                    val event = if(now<dawn) "الإمساك" else "الإفطار"
                    if(seconds >= 86400) secondary += " · $event بعد ${seconds/86400} يوم"
                    else if (android.os.Build.VERSION.SDK_INT>=24 && dims.height>=145 && !compact && !config.optBoolean("hideSecondary")) {
                        // يحدّث المشغّل العدّاد بنفسه دون إيقاظ التطبيق كل ثانية.
                        countdown = if(now<dawn) dawn else dusk
                        secondary += " · المتبقي حتى $event"
                    } else secondary += " · $event بعد ${seconds/3600} س و${seconds%3600/60} د"
                }
                break
            }
        }
        val density = context.resources.displayMetrics.density
        val inset = (dims.width * .085f).coerceIn(12f, 38f)
        val pad = (inset * density).toInt()
        val width = dims.width - inset * 2 - 3
        views.setViewPadding(R.id.feature_content, pad, 0, pad, 0)
        val show = android.view.View.VISIBLE
        val hide = android.view.View.GONE
        val title = dims.height >= 94
        val sub = !compact && !config.optBoolean("hideSecondary") && secondary.isNotBlank() && dims.height>=118
        val available = dims.height * .82f - (if (countdown > 0) 23 else 0) - (if (title) 4 else 0) - (if (sub) 3 else 0)
        val large = expanded || dims.height >= 205
        val unit = available.coerceAtLeast(24f) / (1.5f + (if (title) 1 else 0) + (if (sub) 1 else 0))
        fun line(id:Int, value:String, preferred:Float, height:Float, lines:Int, color:Int) {
            val text = formatDigits(value,numbers)
            type.label(views,id,text,width,height,preferred,color,lines,id!=R.id.feature_widget_secondary)
        }
        val accent = if (dark) 0xffffe1a3.toInt() else 0xff285743.toInt()
        line(R.id.feature_widget_title,defaultTitle,if (large) 19f else 16f,unit,1,accent)
        line(R.id.feature_widget_primary,primary,if (large) 26f else if(compact) 18f else 22f,unit*1.5f,2,fg)
        line(R.id.feature_widget_secondary,secondary,if (large) 18f else 16f,unit,2,fg)
        views.setViewVisibility(R.id.feature_widget_title,if(title) show else hide)
        views.setViewVisibility(R.id.feature_widget_secondary,if(sub) show else hide)
        views.setViewVisibility(R.id.feature_countdown,if(countdown>0L) show else hide)
        if(android.os.Build.VERSION.SDK_INT>=24 && featureKey==KEY_RAMADAN){
            views.setTextColor(R.id.feature_countdown,fg)
            views.setTextViewTextSize(R.id.feature_countdown,TypedValue.COMPLEX_UNIT_SP,type.fit("00:00:00",width,23f,16f))
            views.setChronometerCountDown(R.id.feature_countdown,true)
            views.setChronometer(R.id.feature_countdown,android.os.SystemClock.elapsedRealtime() + (countdown-now).coerceAtLeast(0L),null,countdown>0L)
        }
        if(preview!=null) return views
        val open = Intent(context, MainActivity::class.java).apply {
            action = MainActivity.OPEN_WIDGET_ROUTE
            putExtra(MainActivity.EXTRA_WIDGET_ROUTE,snapshot?.optString("route",defaultRoute) ?: defaultRoute)
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        views.setOnClickPendingIntent(R.id.feature_widget_root, PendingIntent.getActivity(
            context, 41000 + widgetId, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        ))
        return views
    }

    companion object {
        const val KEY_WORSHIP = "worship"
        const val KEY_ADHKAR = "adhkar"
        const val KEY_RAMADAN = "ramadan"
        const val KEY_TASBEEH = "tasbeeh"

        const val SNAPSHOT_STORE = "azkar_feature_widgets"
        const val INSTANCE_STORE = "azkar_widget_instances"
        const val ACTION_QUEUE_STORE = "azkar_tasbeeh_widget_actions"

        fun readSnapshot(context: Context, key: String): JSONObject? = try {
            context.getSharedPreferences(SNAPSHOT_STORE, Context.MODE_PRIVATE)
                .getString("snapshot:$key", null)?.let(::JSONObject)
        } catch (_: Exception) { null }

        fun instanceConfig(context: Context, id: Int): JSONObject = try {
            context.getSharedPreferences(INSTANCE_STORE, Context.MODE_PRIVATE)
                .getString("instance:$id", null)?.let(::JSONObject) ?: JSONObject()
        } catch (_: Exception) { JSONObject() }

        fun formatDigits(value: String, numerals: String): String = value.map { char ->
            when {
                numerals == "latin" && char in '٠'..'٩' -> ('0'.code + (char.code - '٠'.code)).toChar()
                numerals != "latin" && char in '0'..'9' -> ('٠'.code + (char.code - '0'.code)).toChar()
                else -> char
            }
        }.joinToString("")

        fun refreshAll(context: Context, key: String) {
            val provider = providerFor(key) ?: return
            val manager = AppWidgetManager.getInstance(context)
            manager.getAppWidgetIds(ComponentName(context, provider)).forEach { id ->
                manager.updateAppWidget(id, provider.getDeclaredConstructor().newInstance().render(context, id))
            }
        }

        fun providerFor(key: String): Class<out FeatureLauncherWidgetProvider>? = when (key) {
            KEY_WORSHIP -> DailyWorshipWidgetProvider::class.java
            KEY_ADHKAR -> DailyAdhkarWidgetProvider::class.java
            KEY_RAMADAN -> RamadanWidgetProvider::class.java
            KEY_TASBEEH -> ElectronicTasbeehWidgetProvider::class.java
            else -> null
        }

        /** الصفر يختار اللون التلقائي ويُبقي تباين النص مرتبطاً بالخلفية. */
        fun surfaceAlpha(config:JSONObject):Int {
            val value = config.optInt("backgroundAlpha",255)
            return if (value in 51..255) value else 255
        }

        fun background(context:Context,config:JSONObject):Int {
            val custom = config.optInt("backgroundColor")
            if(custom!=0) return custom or Color.BLACK
            val theme=config.optString("theme","system")
            val dark=theme=="dark" || (theme=="system" && context.resources.configuration.uiMode and 0x30 == 0x20)
            return if(dark) 0xff102a23.toInt() else 0xffeff6ef.toInt()
        }
    }
}

class DailyWorshipWidgetProvider : FeatureLauncherWidgetProvider() {
    override val featureKey = KEY_WORSHIP
    override val defaultTitle = "متابعة العبادة اليومية"
    override val defaultRoute = "/worship"
}

class RamadanWidgetProvider : FeatureLauncherWidgetProvider() {
    override val featureKey = KEY_RAMADAN
    override val defaultTitle = "رمضان والإمساكية"
    override val defaultRoute = "/worship/ramadan"
}

class ElectronicTasbeehWidgetProvider : FeatureLauncherWidgetProvider() {
    override val featureKey = KEY_TASBEEH
    override val defaultTitle = "المسبحة الإلكترونية"
    override val defaultRoute = "/tasbeeh"
}

class DailyAdhkarWidgetProvider : FeatureLauncherWidgetProvider() {
    override val featureKey = KEY_ADHKAR
    override val defaultTitle = "أذكار اليوم"
    override val defaultRoute = "/adhkar"
}
