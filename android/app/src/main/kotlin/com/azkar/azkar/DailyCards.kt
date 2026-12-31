package com.azkar.azkar

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

internal object DailyCards {
    const val BOUNDARY = "com.azkar.azkar.ADHKar_BOUNDARY"
    private val shared = listOf("27-91","27-83","27-86","27-87","27-88","27-98")
    private val daytime = listOf("27-96","24-59","92-203","36-128","27-88","24-61","27-98","35-123","35-125","41-136","46-144","27-91")
    private var library:Map<String,String>?=null
    private fun load(context:Context):Map<String,String> {
        library?.let { return it }
        val data = mutableMapOf<String,String>()
        for(name in listOf("azkar","dua")){
            val root = context.assets.open("flutter_assets/assets/data/quick_content_library/$name.json")
                .bufferedReader().use { JSONObject(it.readText()) }
            val items = root.getJSONArray("items")
            for(i in 0 until items.length()){
                val item = items.getJSONObject(i)
                data[item.getString("id").removePrefix("hisn-")] = item.getString("text")
            }
        }
        library = data
        return data
    }
    private fun published(context:Context):List<String> = runCatching {
        val prefs=context.getSharedPreferences(RemembranceWidgetProvider.STORE,0)
        val account=prefs.getString("active_account",null) ?: return emptyList()
        val payload=JSONObject(prefs.getString("content",null) ?: return emptyList())
        if(payload.optString("accountFingerprint")!=account) return emptyList()
        val cards=payload.getJSONArray("cards")
        (0 until cards.length()).mapNotNull { i ->
            val card=cards.getJSONObject(i)
            card.optString("text").takeIf { it.isNotBlank() && card.optString("kind")!="dedication" && card.optString("deceasedName").isBlank() }
        }
    }.getOrDefault(emptyList())

    private fun tick(context:Context,id:Int) = PendingIntent.getBroadcast(context,id,
        Intent(context,DailyAdhkarWidgetProvider::class.java).setAction(BOUNDARY),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    fun cancel(context:Context,id:Int) = context.getSystemService(AlarmManager::class.java).cancel(tick(context,id))

    fun populate(context:Context,views:RemoteViews,config:JSONObject,id:Int,type:WidgetTypography,
                 width:Float,height:Float,fg:Int):String {
        val now = Calendar.getInstance()
        val minute = now.get(Calendar.HOUR_OF_DAY)*60+now.get(Calendar.MINUTE)
        val morning = config.optInt("morning",420)
        val evening = config.optInt("evening",1080)
        if(id>0) {
            val boundary = listOf(morning,evening,morning+60,evening+60).minOf {
                (now.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY,it%1440/60)
                    set(Calendar.MINUTE,it%60)
                    set(Calendar.SECOND,0)
                    set(Calendar.MILLISECOND,0)
                    if(!after(now)) add(Calendar.DAY_OF_YEAR,1)
                }.timeInMillis
            }
            val alarm = context.getSystemService(AlarmManager::class.java)
            if(android.os.Build.VERSION.SDK_INT<31 || alarm.canScheduleExactAlarms())
                alarm.setExact(AlarmManager.RTC,boundary,tick(context,id))
            else alarm.set(AlarmManager.RTC,boundary,tick(context,id))
        }
        val (title,keys) = when {
            (minute-morning+1440)%1440<60 -> "أذكار الصباح" to (listOf("27-95","27-94","27-93")+shared)
            (minute-evening+1440)%1440<60 -> "أذكار المساء" to (listOf("27-97")+shared)
            else -> "ذكر ودعاء" to daytime
        }
        val data = runCatching { load(context) }.getOrDefault(emptyMap())
        views.removeAllViews(R.id.card_flipper)
        val lines = (height/16).toInt().coerceIn(2,9)
        val extra=if(keys===daytime && config.optBoolean("published")) published(context) else emptyList()
        val texts = (keys.mapNotNull { data[it] }+extra)
            .map { it.replace("((","").replace("))","").trim() }
            .filter { type.fits(it,width-8,height-7,lines,12f) }
            .take(16).ifEmpty { listOf("سبحان الله","الحمد لله","الله أكبر") }
        val offset = ((System.currentTimeMillis()/10000)%texts.size).toInt()
        for(index in texts.indices) {
            val text = texts[(index+offset)%texts.size]
            val card = RemoteViews(context.packageName,R.layout.live_card)
            type.label(card,R.id.live_text,text,width-4,height-4,21f,fg,lines,true,11f)
            views.addView(R.id.card_flipper,card)
        }
        return title
    }
}
