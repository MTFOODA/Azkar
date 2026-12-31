package com.azkar.azkar

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.*
import com.azkar.azkar.FeatureLauncherWidgetProvider.Companion as Widgets

/** One durable, account-scoped action log. Re-render from it even if Flutter isn't running. */
internal object InteractiveWidgets {
    const val TAP = "com.azkar.azkar.WIDGET_TAP"
    private val prayers = mapOf(
        "fajr" to "الفجر", "dhuhr" to "الظهر", "asr" to "العصر",
        "maghrib" to "المغرب", "isha" to "العشاء"
    )
    private val daily = mapOf("morning_quran" to "ورد الصباح", "evening_quran" to "ورد المساء", "kahf_quran" to "الكهف")
    private val goals = mapOf(
        "fajr" to R.id.goal_fajr,
        "fajr_tasbeeh" to R.id.goal_fajr_tasbeeh,
        "fajr_quran" to R.id.goal_fajr_quran,
        "dhuhr" to R.id.goal_dhuhr,
        "dhuhr_tasbeeh" to R.id.goal_dhuhr_tasbeeh,
        "dhuhr_quran" to R.id.goal_dhuhr_quran,
        "asr" to R.id.goal_asr,
        "asr_tasbeeh" to R.id.goal_asr_tasbeeh,
        "asr_quran" to R.id.goal_asr_quran,
        "maghrib" to R.id.goal_maghrib,
        "maghrib_tasbeeh" to R.id.goal_maghrib_tasbeeh,
        "maghrib_quran" to R.id.goal_maghrib_quran,
        "isha" to R.id.goal_isha,
        "isha_tasbeeh" to R.id.goal_isha_tasbeeh,
        "isha_quran" to R.id.goal_isha_quran,
        "morning_quran" to R.id.goal_morning_quran,
        "evening_quran" to R.id.goal_evening_quran,
        "kahf_quran" to R.id.goal_kahf_quran,
    )
    private fun friday() = Calendar.getInstance().get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY
    private fun today(time:Long) = SimpleDateFormat("yyyyMMdd",Locale.US).format(Date(time))
    private fun pending(context:Context) = JSONArray(context.getSharedPreferences(Widgets.ACTION_QUEUE_STORE,0).getString("pending","[]"))
    private fun events(context:Context,owner:String,date:String):List<JSONObject> {
        val rows = pending(context)
        return (0 until rows.length()).map { rows.getJSONObject(it) }.filter {
            it.optString("owner")==owner && today(it.optLong("prayerTime",it.optLong("at")))==date
        }
    }

    private val core = listOf("subhan_allah","alhamdulillah","allahu_akbar","salawat")

    fun currentPrayer(context: Context): String? {
        val now = System.currentTimeMillis()
        val day = today(now)
        val times = runCatching {
            val calendar = context.getSharedPreferences(PrayerWidgetProvider.STORE,0)
                .getString("calendar",null) ?: return@runCatching null
            val days = JSONObject(calendar).getJSONArray("days")
            (0 until days.length()).map { days.getJSONObject(it) }
                .firstOrNull { it.optString("date").replace("-","")==day }?.getJSONObject("times")
        }.getOrNull()
        if (times != null) {
            return prayers.keys.lastOrNull { times.optLong(it,Long.MAX_VALUE) <= now }
        }
        val snapshot = Widgets.readSnapshot(context,Widgets.KEY_WORSHIP) ?: return null
        val marks = snapshot.optJSONObject("details")?.takeIf { it.optString("date")==day }?.optJSONObject("marks")
        return prayers.keys.lastOrNull { marks?.optString(it)=="completed" }
    }

    private class Round(context:Context,details:JSONObject,private val events:List<JSONObject>,config:JSONObject,snapshot:JSONObject,date:String) {
        private val keys = details.optJSONArray("order") ?: JSONArray()
        private val order = core + (0 until keys.length()).map { keys.getString(it) }.filterNot { it in core }
        private val labels = details.optJSONObject("labels") ?: JSONObject()
        private val targets = details.optJSONObject("targets") ?: JSONObject()
        private val sameDay = details.optString("date")==date
        private val window = currentPrayer(context)
        val prayer = if (sameDay && details.optString("window","")==window.orEmpty())
            details.optString("prayer").takeIf { it in prayers } ?: window else window
        private val saved = if(sameDay && prayer!=null) details.optJSONObject("sessions")?.optJSONObject(prayer) else null
        private val finished = details.optJSONArray("finished") ?: JSONArray()
        private fun targetFor(key:String):Int = targets.optInt(key,33).takeIf { it in listOf(3,7,10,33,50,100) } ?: 33
        private fun countFor(key:String):Int = (saved?.optInt(key) ?: 0)+events.count {
            it.optString("dhikrId")==key && it.optString("prayer")==prayer
        }
        private val complete = prayer!=null && ((sameDay && (0 until finished.length()).any { finished.optString(it)==prayer }) ||
            events.any { it.optString("goal")==prayer+"_tasbeeh" && it.optBoolean("automatic") })
        private val session = date+":"+prayer.orEmpty()
        private val preferred = config.optString("dhikrId",snapshot.optString("dhikrId")).takeIf { it in order } ?: order.first()
        val id:String = if (prayer!=null && !complete && (config.optString("session")!=session || (preferred in core && countFor(preferred)>=targetFor(preferred))) && !config.optBoolean("preview")) {
            core.firstOrNull { countFor(it)<targetFor(it) } ?: preferred
        } else preferred
        val next = order[(order.indexOf(id)+1)%order.size]
        val previous = order[(order.indexOf(id)+order.size-1)%order.size]
        val target = targetFor(id)
        val tracking:Boolean = !complete && prayer!=null && id in core
        val count:Int = if(tracking) countFor(id).coerceAtMost(target) else
            ((if(sameDay) details.optInt(id) else 0)+events.count { it.optString("dhikrId")==id }) % target
        val title = labels.optString(id,"سبحان الله")
        fun increment(event:JSONObject):String {
            event.put("dhikrId",id)
            if (!tracking) return if(count+1>=target) next else id
            event.put("prayer",prayer)
            if(count+1<target) return id
            val remaining = core.firstOrNull { it!=id && countFor(it)<targetFor(it) }
            if (remaining!=null) return remaining
            event.put("completedGoal",prayer+"_tasbeeh")
            return order.getOrElse(core.size) { order.first() }
        }
        fun saveChoice(config:JSONObject,selected:String) {
            config.put("dhikrId",selected).put("session",session)
        }
    }

    fun receive(context:Context,key:String,intent:Intent) {
        val id = intent.getIntExtra("id",-1)
        val provider = AppWidgetManager.getInstance(context).getAppWidgetInfo(id)?.provider ?: return
        if (provider.packageName!=context.packageName || provider.className!=Widgets.providerFor(key)?.name) return
        val owner = context.getSharedPreferences(Widgets.SNAPSHOT_STORE,0).getString("active_namespace",null) ?: return
        val now = System.currentTimeMillis()
        val date = today(now)
        if(intent.getStringExtra("owner")!=owner || intent.getStringExtra("day")!=date) {
            Widgets.refreshAll(context,key)
            return
        }
        val snapshot = Widgets.readSnapshot(context,key) ?: return
        if(snapshot.optString("ownerNamespace")!=owner) return
        val details = snapshot.optJSONObject("details") ?: JSONObject()
        val events = events(context,owner,date)
        val event = JSONObject().put("id",UUID.randomUUID().toString()).put("owner",owner).put("at",now)
        val config = Widgets.instanceConfig(context,id)
        when(key) {
            Widgets.KEY_WORSHIP -> {
                val goal = intent.getStringExtra("goal") ?: return
                if(goal !in goals || (goal=="kahf_quran" && !friday()) || events.any { !it.optBoolean("snoozed") && it.optString("goal")==goal }) return
                if(details.optString("date")==date && details.optJSONObject("marks")?.optString(goal,"open")!="open") return
                event.put("goal",goal)
                if (goal in prayers) runCatching {
                    val raw = context.getSharedPreferences(PrayerWidgetProvider.STORE,0).getString("calendar",null) ?: return@runCatching
                    val calendar = JSONObject(raw)
                    val days = calendar.getJSONArray("days")
                    val index = (0 until days.length()).first { days.getJSONObject(it).getString("date").replace("-","")==date }
                    event.put("prayerTime",days.getJSONObject(index).getJSONObject("times").getLong(goal))
                    event.put("timezone",calendar.getString("timezone"))
                }
            }
            Widgets.KEY_TASBEEH -> {
                val round = Round(context,details,events,config,snapshot,date)
                val selected = when(intent.getStringExtra("goal")){
                    "next" -> round.next
                    "previous" -> round.previous
                    "increment" -> round.increment(event)
                    else -> return
                }
                event.put("selected",selected)
                if(!config.has("dhikrId") || selected!=round.id || !config.has("session") || config.optString("session")!=date+":"+round.prayer.orEmpty()) {
                    round.saveChoice(config,selected)
                    context.getSharedPreferences(Widgets.INSTANCE_STORE,0).edit().putString("instance:$id",config.toString()).apply()
                }
            }
            else -> return
        }
        val queue = pending(context).put(event)
        if (event.has("completedGoal")) {
            queue.put(JSONObject().put("id",UUID.randomUUID().toString()).put("at",now)
                .put("owner",owner).put("goal",event.getString("completedGoal")).put("automatic",true))
        }
        context.getSharedPreferences(Widgets.ACTION_QUEUE_STORE,0).edit()
            .putString("pending",queue.toString()).putString("last_action",event.getString("id")).commit()
        Widgets.refreshAll(context,key)
        if(event.has("completedGoal")) Widgets.refreshAll(context,Widgets.KEY_WORSHIP)
    }

    fun render(context:Context,id:Int,provider:FeatureLauncherWidgetProvider,preview:JSONObject?):RemoteViews {
        val key = provider.featureKey
        val layout = when(key){
            Widgets.KEY_TASBEEH -> R.layout.live_tasbeeh
            Widgets.KEY_WORSHIP -> R.layout.live_worship
            else -> R.layout.live_adhkar
        }
        val views = RemoteViews(context.packageName,layout)
        val config = preview ?: Widgets.instanceConfig(context,id)
        val size = WidgetTypography.bounds(context,id,config)
        val snapshot = Widgets.readSnapshot(context,key) ?: JSONObject()
        val owner = snapshot.optString("ownerNamespace")
        val date = today(System.currentTimeMillis())
        val details = snapshot.optJSONObject("details") ?: JSONObject()
        val events = if(key==Widgets.KEY_ADHKAR) emptyList() else events(context,owner,date)
        val bg = Widgets.background(context,config)
        val dark = Color.luminance(bg)<.35
        val fg = if(dark) Color.WHITE else 0xff112f25.toInt()
        val accent = if(dark) 0xffffdd9d.toInt() else 0xff155747.toInt()
        val type = WidgetTypography(context,config)
        val density = context.resources.displayMetrics.density
        val w = size.width * (if(key==Widgets.KEY_WORSHIP) .91f else .87f)
        val h = size.height * (if(key==Widgets.KEY_WORSHIP) .9f else .85f)
        val x = ((size.width-w)*density/2).toInt()
        val y = ((size.height-h)*density/2).toInt()
        views.setViewPadding(R.id.feature_content,x,y,x,y)
        // Give the launcher a resource-backed surface independent of the tile bitmaps.
        if (key == Widgets.KEY_WORSHIP && config.optInt("backgroundColor") == 0) {
            views.setImageViewResource(R.id.feature_background,
                if (dark) R.drawable.worship_surface_dark else R.drawable.worship_surface_light)
        } else {
            views.setImageViewBitmap(R.id.feature_background, RemembranceCardRenderer.surface(context,size,bg))
        }
        views.setInt(R.id.feature_background,"setImageAlpha",Widgets.surfaceAlpha(config))
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val open = Intent(context,MainActivity::class.java).setAction(MainActivity.OPEN_WIDGET_ROUTE)
            .putExtra(MainActivity.EXTRA_WIDGET_ROUTE,provider.defaultRoute)
            .setFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        views.setOnClickPendingIntent(R.id.feature_widget_root,PendingIntent.getActivity(context,41000+id,open,flags))
        fun click(view:Int,goal:String) {
            if(preview!=null) return
            val action = Intent(context,provider.javaClass).setAction(TAP)
                .setData(Uri.parse("azkar-widget://tap/$id/$goal/$date/$owner"))
                .putExtra("goal",goal).putExtra("id",id).putExtra("day",date).putExtra("owner",owner)
            views.setOnClickPendingIntent(view,PendingIntent.getBroadcast(context,id,action,flags))
        }
        fun digits(value:String) = Widgets.formatDigits(value,config.optString("numerals","arabic"))
        val title = when(key) {
            Widgets.KEY_WORSHIP -> {
                val marks = if(details.optString("date")==date) details.optJSONObject("marks") else null
                var done = 0
                var total = 0
                val kahf = friday()
                views.setViewVisibility(R.id.goal_kahf_quran,if(kahf) android.view.View.VISIBLE else android.view.View.GONE)
                for ((goal,view) in goals) {
                    if (goal=="kahf_quran" && !kahf) continue
                    val mark = marks?.optString(goal)
                    val excluded = mark=="notApplicable"
                    val checked = !excluded && (mark=="completed" || events.any { !it.optBoolean("snoozed") && it.optString("goal")==goal })
                    if(!excluded) total++
                    if(checked) done++
                    val prayer = prayers[goal.substringBefore('_')]
                    val label = daily[goal] ?: prayers[goal] ?: if (goal.endsWith("_tasbeeh")) "تسبيح" else "ورد"
                    val width = w / (if(goal in daily) (if(kahf) 3 else 2) else 5)
                    val tint = when {
                        excluded -> 0x147f7f7f
                        checked -> 0xff137457.toInt()
                        goal in prayers -> if(dark) 0x32ffdc96 else 0x25a67518
                        goal in daily -> if(dark) 0x2826dba0 else 0x1b16806a
                        else -> if(dark) 0x1bffffff else 0x10165c46
                    }
                    val ink = when {
                        checked -> Color.WHITE
                        goal in prayers || goal=="kahf_quran" -> if(dark) accent else 0xff714619.toInt()
                        else -> fg
                    }
                    val badge = when { excluded -> "—"; checked -> "✓"; else -> "" }
                    val text = if(badge.isEmpty()) label else "$label $badge"
                    type.label(views,view,text,width,h*.19f,if(goal in prayers || goal in daily) 15f else 13f,ink,1,true,8f,tint)
                    val description = if (prayer!=null && goal !in prayers) "$label $prayer" else label
                    views.setContentDescription(view,description + when {excluded -> " غير منطبق"; checked -> " تم";else -> "، اضغط للإتمام"})
                    click(view,goal)
                }
                type.worshipProgress(views,w,done,total,dark)
                val percent = if(total==0) 0 else (done*100+total/2)/total
                when {
                    total==0 -> "لا أهداف منطبقة"
                    done==total -> "تقبّل الله منك · $done من $total"
                    else -> "عبادات اليوم · $done من $total · $percent٪"
                }
            }
            Widgets.KEY_TASBEEH -> {
                if(preview!=null) config.put("preview",true)
                val round = Round(context,details,events,config,snapshot,date)
                type.counter(views,digits(round.count.toString()),digits(round.target.toString()),minOf(w*.49f,h*.68f),round.count.toFloat()/round.target,Color.WHITE)
                for ((view,name) in listOf(R.id.bead_next to "next", R.id.bead_previous to "previous")){
                    val side=minOf(w*.22f,h*.45f,50f)
                    type.label(views,view,if(name=="next") "\u200e❮\u200e" else "\u200e❯\u200e",side,side,26f,accent,1,true,14f,if(dark) 0x24ffffff else 0x17155747)
                    views.setContentDescription(view,if(name=="next") "الذكر التالي" else "الذكر السابق")
                    click(view,name)
                }
                click(R.id.feature_widget_increment,"increment")
                if(round.tracking) "${prayers[round.prayer]} · ${round.title}" else round.title
            }
            else -> "✦  "+DailyCards.populate(context,views,config,if(preview==null) id else 0,type,w,h*.75f,fg)+"  ✦"
        }
        type.label(views,R.id.feature_widget_title,digits(title),w,if(key==Widgets.KEY_TASBEEH) h*.29f else if(key==Widgets.KEY_WORSHIP) h*.17f else h*.22f,20f,if(key==Widgets.KEY_ADHKAR) accent else fg,if(key==Widgets.KEY_TASBEEH) 3 else 1,true,8f)
        return views
    }
}
