package com.azkar.azkar

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.*
import android.util.SizeF
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.*
import kotlin.math.*

/** يقرأ ألوان ومسار Flutter المحسوبين للموقع المحفوظ من دون حساب فلكي آخر. */
internal object RamadanSky {
    const val REFRESH = "com.azkar.azkar.SKY"

    /** مؤقّت واحد غير موقظ لجميع النسخ، ولا يحتاج إلى إذن المنبهات الدقيقة. */
    private fun tick(context: Context) = PendingIntent.getBroadcast(context,903,
        Intent(context,RamadanWidgetProvider::class.java).setAction(REFRESH),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

    fun cancel(context: Context) = context.getSystemService(AlarmManager::class.java).cancel(tick(context))

    /** لا نعرض شمس يوم سابق عند انتهاء بيانات التقويم. */
    fun frame(context: Context, schedule: Boolean): JSONArray? {
        val raw = context.getSharedPreferences(PrayerWidgetProvider.STORE,0).getString("calendar",null) ?: return null
        val calendar = runCatching { JSONObject(raw) }.getOrNull() ?: return null
        val days = calendar.optJSONArray("days") ?: return null
        val now = System.currentTimeMillis()
        val date = SimpleDateFormat("yyyy-MM-dd",Locale.US).apply {
            timeZone = TimeZone.getTimeZone(calendar.optString("timezone"))
        }.format(Date(now))
        var frame: JSONArray? = null
        for (i in 0 until days.length()) {
            val day = days.optJSONObject(i) ?: continue
            if (day.optString("date") != date) continue
            val frames = day.optJSONArray("sky") ?: break
            for (j in 0 until frames.length()) {
                val entry = frames.getJSONArray(j)
                if (entry.getLong(0) > now) {
                    if (schedule) context.getSystemService(AlarmManager::class.java)
                        .setAndAllowWhileIdle(AlarmManager.RTC,entry.getLong(0),tick(context))
                    break
                }
                frame = entry
            }
            break
        }
        return frame
    }

    /** ترسم لقطة ساكنة للسماء والتلال تحت النقش وحدود البطاقة. */
    fun draw(canvas: Canvas, size: SizeF, frame: JSONArray) {
        val w = size.width
        val h = size.height
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.shader = LinearGradient(0f,0f,0f,h,IntArray(3){frame.getLong(it+1).toInt()},null,Shader.TileMode.CLAMP)
        canvas.drawRect(0f,0f,w,h,p)
        p.shader = null
        val sun = frame.getDouble(4).toFloat()
        val night = frame.getDouble(5).toFloat()
        if (night > 0f) {
            p.color = Color.argb((night*220).toInt(),255,255,242)
            for(i in 0..53) canvas.drawCircle((i*79%101)*w/101,(i*i*17%97)*h/121,.45f+i%3*.36f,p)
            val moon = Path().apply { addCircle(.74f*w,.28f*h,.105f*h,Path.Direction.CW) }
            moon.op(Path().apply { addCircle(.74f*w+.041f*h,.25f*h,.095f*h,Path.Direction.CW) },Path.Op.DIFFERENCE)
            canvas.drawPath(moon,p)
        }
        if (sun >= 0f) {
            val x = (.1f+.8f*sun)*w
            val y = (.83f-.63f*sin(PI*sun).toFloat())*h
            val r = h*.084f
            p.color = 0xfffff3c6.toInt()
            p.shader = RadialGradient(x,y,r*4,0xffffefbc.toInt(),0x00ffe7ac,Shader.TileMode.CLAMP)
            canvas.drawCircle(x,y,r*4,p)
            p.shader = null
            canvas.drawCircle(x,y,r,p)
            p.color = 0x28ffffff
            for(i in 0..2) canvas.drawOval((.08f+i*.32f)*w,(.2f+i*.1f)*h,(.32f+i*.32f)*w,(.28f+i*.1f)*h,p)
        }
        for(i in 0..1) {
            val y = h*(.81f+i*.09f)
            p.color = if(i==0) 0x66204162 else 0x9006142a.toInt()
            canvas.drawPath(Path().apply {
                moveTo(0f,y)
                cubicTo(.23f*w,y-.25f*h,.35f*w,y+.31f*h,.61f*w,y)
                quadTo(.82f*w,y-.24f*h+i*h*.1f,w,y)
                lineTo(w,h); lineTo(0f,h); close()
            },p)
        }
        canvas.drawColor(0x7006142a)
    }
}
