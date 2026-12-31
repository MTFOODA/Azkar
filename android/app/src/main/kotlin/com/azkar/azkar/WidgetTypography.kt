package com.azkar.azkar

import android.content.Context
import android.graphics.Typeface
import android.graphics.Bitmap
import android.graphics.Canvas
import android.text.Layout
import android.text.TextUtils
import android.os.Build
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import android.util.SizeF
import android.util.TypedValue
import android.widget.RemoteViews
import org.json.JSONObject

/** Measure the actual Arabic glyphs against the host's dp bounds, including system font scaling. */
internal class WidgetTypography(private val context: Context, config: JSONObject) {
    val scale = config.optDouble("textScale", 1.0).toFloat().coerceIn(.7f, 1.5f)
    private val metrics = context.resources.displayMetrics
    private val paint = TextPaint(TextPaint.ANTI_ALIAS_FLAG)
    private fun face(bold: Boolean): Typeface = if (Build.VERSION.SDK_INT >= 26) {
        context.resources.getFont(if (bold) R.font.widget_plex_bold else R.font.widget_plex_medium)
    } else Typeface.DEFAULT

    fun fit(text: String, width: Float, height: Float, preferred: Float,
            lines: Int = 1, bold: Boolean = true, floor: Float = 11f): Float {
        paint.typeface = face(bold)
        val pixels = (width * metrics.density).toInt().coerceAtLeast(1)
        var sp = (preferred * scale).coerceAtLeast(floor)
        while (sp > floor) {
            paint.textSize = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, sp, metrics)
            val layout = StaticLayout.Builder.obtain(text, 0, text.length, paint, pixels)
                .setTextDirection(TextDirectionHeuristics.RTL)
                .setIncludePad(false).setMaxLines(lines + 1).build()
            if (layout.lineCount <= lines && layout.height <= height * metrics.density) return sp
            sp -= .5f
        }
        return floor
    }

    fun fits(text:String,width:Float,height:Float,lines:Int,sp:Float):Boolean {
        paint.typeface = face(true)
        paint.textSize = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP,sp,metrics)
        val layout = StaticLayout.Builder.obtain(text,0,text.length,paint,(width*metrics.density).toInt().coerceAtLeast(1))
            .setIncludePad(false).setTextDirection(TextDirectionHeuristics.RTL).build()
        return layout.lineCount<=lines && layout.height<=height*metrics.density
    }

    fun size(views: RemoteViews, id: Int, sp: Float) =
        views.setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, sp)

    // Some launchers replace resource fonts with a thin system face. Rasterize only static
    // labels and retain their text for screen readers. Clock, timer and buttons stay live.
    fun label(views: RemoteViews, id: Int, text: String, width: Float, height: Float,
              preferred: Float, color: Int, lines: Int = 1, bold: Boolean = true, floor: Float = 11f, pill: Int = 0) {
        val cacheKey = listOf(text, width, height, preferred, color, lines, bold, floor, pill, scale,
            metrics.densityDpi, context.resources.configuration.fontScale, id==R.id.live_text).joinToString("|")
        labelCache.get(cacheKey)?.let { cached ->
            views.setImageViewBitmap(id, cached)
            views.setContentDescription(id, text)
            return
        }
        val inset = if (pill != 0) minOf(4f, width*.08f) else 0f
        val sp = fit(text, width - inset*2, (height - inset).coerceAtLeast(1f), preferred, lines, bold, floor)
        val w = (width * metrics.density).toInt().coerceIn(1, 1440)
        val h = (height * metrics.density).toInt().coerceIn(1, 640)
        paint.color = color
        paint.textSize = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, sp, metrics)
        val pad = (inset*metrics.density).toInt()
        val paragraph = StaticLayout.Builder.obtain(text, 0, text.length, paint, (w-pad*2).coerceAtLeast(1))
            .setTextDirection(TextDirectionHeuristics.RTL).setAlignment(Layout.Alignment.ALIGN_CENTER)
            .setIncludePad(false).setMaxLines(lines).setEllipsize(TextUtils.TruncateAt.END).build()
        val drawHeight = if(pill != 0) h else minOf(h, paragraph.height+4).coerceAtLeast(1)
        // The flipper retains every card at once. Bound its combined bitmap footprint.
        val zoom = if(id==R.id.live_text) minOf(1f,480f/w,210f/drawHeight) else 1f
        val image = Bitmap.createBitmap(maxOf(1,(w*zoom).toInt()),maxOf(1,(drawHeight*zoom).toInt()), Bitmap.Config.ARGB_8888)
        image.density = metrics.densityDpi
        val canvas = Canvas(image)
        canvas.scale(zoom,zoom)
        if (pill != 0) {
            val radius = minOf(w,h)*.26f
            val gap = metrics.density
            canvas.drawRoundRect(gap,gap,w-gap,h-gap,radius,radius,android.graphics.Paint(1).apply { this.color = pill })
        }
        canvas.translate(pad.toFloat(), (drawHeight - paragraph.height) / 2f)
        paragraph.draw(canvas)
        labelCache.put(cacheKey, image)
        views.setImageViewBitmap(id, image)
        views.setContentDescription(id, text)
    }

    /** One segment per applicable action. Fill from the right on Arabic launchers. */
    fun worshipProgress(views: RemoteViews, width: Float, done: Int, total: Int, dark: Boolean) {
        val w = (width * metrics.density).toInt().coerceIn(1, 1440)
        val h = (metrics.density * 6).toInt().coerceAtLeast(3)
        val image = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(image)
        val pen = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG)
        val step = w.toFloat() / total.coerceAtLeast(1)
        for (i in 0 until total) {
            val right = w - i * step
            pen.color = if (i < done) {
                if (dark) 0xffffd894.toInt() else 0xff137457.toInt()
            } else if (dark) 0x32ffffff else 0x24165747
            canvas.drawRoundRect(right - step * .92f, h * .15f, right - step * .08f,
                h * .65f, h.toFloat(), h.toFloat(), pen)
        }
        views.setImageViewBitmap(R.id.worship_progress, image)
    }

    fun counter(views:RemoteViews,value:String,target:String,diameter:Float,progress:Float,ink:Int) {
        val size = (diameter*metrics.density).toInt().coerceIn(1,640)
        val image = Bitmap.createBitmap(size,size,Bitmap.Config.ARGB_8888)
        val canvas = Canvas(image)
        val ring = android.graphics.Paint(1)
        val c = size*.5f
        ring.color = 0xff155747.toInt()
        canvas.drawCircle(c,c,c,ring)
        ring.style = android.graphics.Paint.Style.STROKE
        ring.strokeWidth = size*.05f
        ring.strokeCap = android.graphics.Paint.Cap.ROUND
        ring.color = 0xff508476.toInt()
        canvas.drawCircle(c,c,c*.91f,ring)
        ring.color = 0xffffd791.toInt()
        val p = size*.045f
        canvas.drawArc(p,p,size-p,size-p,-90f,360f*progress,false,ring)
        ring.style = android.graphics.Paint.Style.FILL
        ring.color = ink
        ring.typeface = face(true)
        ring.textAlign = android.graphics.Paint.Align.CENTER
        ring.textSize = size*.35f
        ring.textSize *= minOf(1f,size*.72f/ring.measureText(value))
        canvas.drawText(value,c,c*.84f-(ring.descent()+ring.ascent())*.5f,ring)
        ring.textSize = size*.16f
        ring.color = 0xffffdd9d.toInt()
        val goal = "من $target"
        ring.textSize *= minOf(1f,size*.68f/ring.measureText(goal))
        canvas.drawText(goal,c,c*1.4f-(ring.descent()+ring.ascent())*.5f,ring)
        views.setImageViewBitmap(R.id.feature_widget_increment,image)
        views.setContentDescription(R.id.feature_widget_increment,"زيادة التسبيح · $value من $target")
    }

    companion object {
        private val labelCache = object:android.util.LruCache<String,Bitmap>(4*1024*1024) {
            override fun sizeOf(key:String,value:Bitmap) = value.allocationByteCount
        }
        // A catalog preview has no Android widget ID yet. Bound instances always use the host's size.
        fun bounds(context: Context, id: Int, config: JSONObject, prayer: Boolean = false): SizeF {
            if (id > 0) return RemembranceCardRenderer.widgetSize(context, id)
            return when (config.optString("size")) {
                "compact" -> SizeF(if (prayer) 250f else 210f, if (prayer) 72f else 96f)
                "expanded" -> SizeF(354f, if (prayer) 152f else 218f)
                else -> SizeF(338f, if (prayer) 100f else 176f)
            }
        }
    }
}
