package com.azkar.azkar

import io.flutter.embedding.android.FlutterActivity
import android.content.Intent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.pm.ApplicationInfo
import android.hardware.*
import java.io.File
import kotlin.concurrent.thread
import io.flutter.plugin.common.EventChannel
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val actionsChanged = android.content.SharedPreferences.OnSharedPreferenceChangeListener { _,key ->
        if(key=="last_action") flutterEngine?.let {
            MethodChannel(it.dartExecutor.binaryMessenger, HOME_WIDGET_CHANNEL).invokeMethod("widgetAction",null)
        }
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // An in-place update from flutter run keeps the extracted JIT snapshots.
        // AOT builds use the packaged native libraries. Never touch app documents.
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) {
            val data = applicationInfo.dataDir
            thread(name = "azkar-debug-assets", isDaemon = true) {
                try {
                    val extracted = File(File(data).canonicalFile, "app_flutter/flutter_assets")
                    if (!extracted.isDirectory || extracted.canonicalFile != extracted) return@thread
                    for (name in listOf("kernel_blob.bin", "isolate_snapshot_data", "vm_snapshot_data")) {
                        val snapshot = File(extracted, name)
                        if (snapshot.isFile) snapshot.delete()
                    }
                } catch (_: java.io.IOException) {
                    // Best effort only. A later start can retry when storage is available.
                }
            }
        }
        getSharedPreferences(FeatureLauncherWidgetProvider.ACTION_QUEUE_STORE,0)
            .registerOnSharedPreferenceChangeListener(actionsChanged)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger,"azkar/heading").setStreamHandler(heading)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HOME_WIDGET_CHANNEL)
            .setMethodCallHandler(::handleHomeWidgetCall)
    }

    /** يحول الشمال المغناطيسي إلى الحقيقي ويحرّر الحساس عند مغادرة الصفحة. */
    private val heading = object: EventChannel.StreamHandler, SensorEventListener {
        var sink: EventChannel.EventSink? = null
        var declination=0f
        val manager by lazy { getSystemService(Context.SENSOR_SERVICE) as SensorManager }
        override fun onListen(arguments:Any?,events:EventChannel.EventSink){
            val args=arguments as List<*>
            val sensor=manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
            if(sensor==null){events.error("unavailable","No compass",null);return}
            declination=GeomagneticField((args[0] as Number).toFloat(),(args[1] as Number).toFloat(),0f,System.currentTimeMillis()).declination
            sink=events
            if (!manager.registerListener(this,sensor,SensorManager.SENSOR_DELAY_UI)) {
                sink=null
                events.error("unavailable","Could not start compass",null)
            }
        }
        override fun onSensorChanged(event:SensorEvent){
            val matrix=FloatArray(9)
            SensorManager.getRotationMatrixFromVector(matrix,event.values)
            val azimuth=SensorManager.getOrientation(matrix,FloatArray(3))[0]
            @Suppress("DEPRECATION")
            val rotation=windowManager.defaultDisplay.rotation
            sink?.success((Math.toDegrees(azimuth.toDouble())+declination+rotation*90+360)%360)
        }
        override fun onAccuracyChanged(sensor:Sensor?,accuracy:Int){}
        override fun onCancel(arguments:Any?){manager.unregisterListener(this);sink=null}
    }
    override fun onDestroy(){
        getSharedPreferences(FeatureLauncherWidgetProvider.ACTION_QUEUE_STORE,0)
            .unregisterOnSharedPreferenceChangeListener(actionsChanged)
        heading.onCancel(null)
        super.onDestroy()
    }

    override fun getInitialRoute(): String? =
        widgetRoute(intent) ?: if (intent?.action == PrayerWidgetProvider.OPEN_PRAYER) "/worship"
        else if (intent?.action == RemembranceWidgetProvider.OPEN_CONTENT) contentRoute(intent)
        else super.getInitialRoute()

    private fun contentRoute(intent: Intent): String {
        val route = intent.getStringExtra("content_route") ?: "/"
        return if (route == "/" || route in listOf("/azkar", "/dua", "/dedications", "/dashboard") ||
            Regex("^/m/[a-z0-9-]+$").matches(route)) route else "/"
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val featureRoute = widgetRoute(intent)
        if (featureRoute != null) {
            flutterEngine?.navigationChannel?.pushRoute(featureRoute)
        } else if (intent.action == PrayerWidgetProvider.OPEN_PRAYER) {
            flutterEngine?.navigationChannel?.pushRoute("/worship")
        } else if (intent.action == RemembranceWidgetProvider.OPEN_CONTENT) {
            flutterEngine?.navigationChannel?.pushRoute(contentRoute(intent))
        }
    }

    private fun widgetRoute(intent: Intent?): String? {
        if (intent?.action != OPEN_WIDGET_ROUTE) return null
        val route = intent.getStringExtra(EXTRA_WIDGET_ROUTE) ?: return "/"
        if (route.length > 512 || route.any { it.isISOControl() }) return "/"
        val path = route.substringBefore('?')
        return if (path in setOf(
            "/worship/notifications", "/worship/notification-center", "/worship", "/worship/ramadan", "/tasbeeh", "/quran", "/quran/program", "/quran/tafsir",
            "/login", "/widgets/settings", "/adhkar", "/progress", "/qibla",
        )) route else "/"
    }

    private fun handleHomeWidgetCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                // تظل قناة الصلاة والخلفية مملوكة للإضافة في كل محركات فلاتر.
                "supportsPin" -> result.success(android.os.Build.VERSION.SDK_INT >= 26 && AppWidgetManager.getInstance(this).isRequestPinAppWidgetSupported)
                "requestPin" -> result.success(requestPin(PrayerWidgetProvider::class.java))
                "requestPinRemembrance" -> result.success(requestPin(RemembranceWidgetProvider::class.java))
                "updateFeatureSnapshot" -> updateFeatureSnapshot(call, result)
                "requestPinFeature" -> {
                    val key = (call.arguments as? Map<*, *>)?.get("key") as? String
                    val provider = key?.let(FeatureLauncherWidgetProvider::providerFor)
                    result.success(provider?.let(::requestPin) ?: false)
                }
                "selectFeatureNamespace" -> {
                    val namespace = call.arguments as? String ?: error("Widget namespace missing.")
                    require(namespace.matches(Regex("[a-f0-9]{24}")))
                    val store = getSharedPreferences(FeatureLauncherWidgetProvider.SNAPSHOT_STORE, Context.MODE_PRIVATE)
                    if (store.getString("active_namespace", null) != namespace) {
                        val editor = store.edit().putString("active_namespace", namespace)
                        listOf("worship", "adhkar", "ramadan", "tasbeeh")
                            .forEach { editor.remove("snapshot:$it") }
                        editor.commit()
                        listOf("worship", "adhkar", "ramadan", "tasbeeh")
                            .forEach { FeatureLauncherWidgetProvider.refreshAll(this, it) }
                    }
                    result.success(null)
                }
                "currentTasbeehPrayer" -> result.success(InteractiveWidgets.currentPrayer(this))
                "getFeatureWidgetInstances" -> result.success(featureWidgetInstances())
                "previewInstance" -> previewInstance(call, result)
                "saveFeatureWidgetInstance" -> saveFeatureWidgetInstance(call, result)
                "drainTasbeehWidgetActions" -> {
                    val actions = getSharedPreferences(FeatureLauncherWidgetProvider.ACTION_QUEUE_STORE, Context.MODE_PRIVATE)
                        .getString("pending", "[]") ?: "[]"
                    val active = getSharedPreferences(FeatureLauncherWidgetProvider.SNAPSHOT_STORE,0).getString("active_namespace",null)
                    result.success(JSONArray(actions).let { array -> List(array.length()) { i -> array.getJSONObject(i).toMap() }.filter { active != null && it["owner"] == active } })
                }
                "ackTasbeehWidgetActions" -> ackTasbeehActions(call, result)
                else -> result.notImplemented()
            }
        } catch (error: Exception) {
            result.error("WIDGET_BRIDGE", error.message ?: "Widget request failed", null)
        }
    }

    private fun requestPin(provider: Class<out android.appwidget.AppWidgetProvider>): Boolean {
        if (android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(this)
        return manager.isRequestPinAppWidgetSupported && manager.requestPinAppWidget(ComponentName(this, provider), null, null)
    }

    // Repeated taps can update the snapshot faster than the launcher draws.
    private val pendingRenders = mutableSetOf<String>()
    private val renderHandler = android.os.Handler(android.os.Looper.getMainLooper())

    private fun updateFeatureSnapshot(call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments as? Map<*, *> ?: error("Snapshot arguments missing.")
        val key = args["key"] as? String ?: error("Widget key missing.")
        require(FeatureLauncherWidgetProvider.providerFor(key) != null)
        val json = JSONObject(args["snapshot"] as? String ?: "")
        require(json.optInt("version") == 1)
        val store = getSharedPreferences(FeatureLauncherWidgetProvider.SNAPSHOT_STORE, Context.MODE_PRIVATE)
        require(json.optString("ownerNamespace") == store.getString("active_namespace", null))
        store.edit()
            .putString("snapshot:$key", json.toString()).apply()
        if (pendingRenders.add(key)) {
            renderHandler.postDelayed({
                pendingRenders.remove(key)
                FeatureLauncherWidgetProvider.refreshAll(applicationContext,key)
            }, if (key==FeatureLauncherWidgetProvider.KEY_TASBEEH) 120L else 0L)
        }
        result.success(null)
    }

    private fun featureWidgetInstances(): List<Map<String, Any>> {
        val manager = AppWidgetManager.getInstance(this)
        val originals = listOf(
            "prayer" to PrayerWidgetProvider::class.java,
            "remembrance" to RemembranceWidgetProvider::class.java,
        ).flatMap { (key, provider) ->
            manager.getAppWidgetIds(ComponentName(this, provider)).map { id -> mapOf("id" to id, "key" to key) }
        }
        val features = listOf(
            FeatureLauncherWidgetProvider.KEY_WORSHIP,
            FeatureLauncherWidgetProvider.KEY_ADHKAR,
            FeatureLauncherWidgetProvider.KEY_RAMADAN,
            FeatureLauncherWidgetProvider.KEY_TASBEEH,

        ).flatMap { key ->
            val provider = FeatureLauncherWidgetProvider.providerFor(key) ?: return@flatMap emptyList()
            manager.getAppWidgetIds(ComponentName(this, provider)).map { id -> mapOf("id" to id, "key" to key) }
        }
        return (originals + features).map { row -> row + ("settings" to FeatureLauncherWidgetProvider.instanceConfig(this,row["id"] as Int).toString()) }
    }

    /** نرسم RemoteViews نفسها في مقاس النسخة من دون حفظ التعديلات المؤقتة. */
    private fun previewInstance(call: MethodCall,result:MethodChannel.Result) {
        val id = call.argument<Int>("id") ?: error("Missing id")
        val key = if (id == 0) call.argument<String>("catalogKey") ?: error("Missing widget type")
            else featureWidgetInstances().first { it["id"] == id }["key"] as String
        val config = JSONObject(call.argument<String>("settings") ?: "{}")
        val views = when(key){
            "prayer" -> PrayerWidgetProvider.render(this,id,config)
            "remembrance" -> remembrancePreview(this,id,config)
            else -> FeatureLauncherWidgetProvider.providerFor(key)!!.getDeclaredConstructor().newInstance().render(this,id,config)
        }
        val view = views.apply(this,android.widget.FrameLayout(this))
        val dims = WidgetTypography.bounds(this,id,config,prayer=key=="prayer")
        val density = resources.displayMetrics.density
        val w = (dims.width*density).toInt().coerceIn(1,4096)
        val h = (dims.height*density).toInt().coerceIn(1,4096)
        view.measure(android.view.View.MeasureSpec.makeMeasureSpec(w,1073741824),android.view.View.MeasureSpec.makeMeasureSpec(h,1073741824))
        view.layout(0,0,w,h)
        val scale = minOf(1f,720f/maxOf(w,h))
        val bitmap = android.graphics.Bitmap.createBitmap(maxOf(1,(w*scale).toInt()),maxOf(1,(h*scale).toInt()),android.graphics.Bitmap.Config.ARGB_8888)
        view.draw(android.graphics.Canvas(bitmap).apply { scale(scale,scale) })
        Thread {
            val bytes = runCatching { java.io.ByteArrayOutputStream().use { out ->
                bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG,100,out)
                out.toByteArray()
            } }.getOrNull()
            bitmap.recycle()
            runOnUiThread { result.success(bytes) }
        }.start()
    }

    private fun saveFeatureWidgetInstance(call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments as? Map<*, *> ?: error("Instance settings missing.")
        val id = (args["id"] as? Number)?.toInt() ?: error("Widget instance ID missing.")
        val json = JSONObject(args["settings"] as? String ?: "")
        require(json.optString("size", "standard") in setOf("compact", "standard", "expanded"))
        require(json.optString("numerals", "arabic") in setOf("arabic", "latin"))
        if (json.has("textScale")) require(json.getDouble("textScale") in 0.7..1.5)
        if (json.has("backgroundAlpha")) require(json.getInt("backgroundAlpha") in 0..255)
        val validTheme = json.optString("theme", "system") in setOf("system", "light", "dark")
        require(validTheme)
        if (json.has("dhikrId")) require(json.getString("dhikrId") in setOf(
            "subhan_allah", "alhamdulillah", "allahu_akbar", "astaghfirullah", "tahlil","subhan_bihamdih","subhan_azim","hawqala","salawat",
            "hisn-27-96","hisn-27-98","hisn-130-259","hisn-130-256","hisn-27-94",
        ))
        val widgetKey = featureWidgetInstances().firstOrNull { (it["id"] as Int) == id }?.get("key") as? String
            ?: error("Widget instance is no longer installed.")

        getSharedPreferences(FeatureLauncherWidgetProvider.INSTANCE_STORE, Context.MODE_PRIVATE).edit()
            .putString("instance:$id", json.toString()).commit()
        when(widgetKey) {
            "prayer" -> PrayerWidgetProvider.refreshAll(this)
            "remembrance" -> RemembranceWidgetProvider.refreshAll(this)
            else -> FeatureLauncherWidgetProvider.refreshAll(this, widgetKey)
        }
        result.success(null)
    }

    private fun ackTasbeehActions(call: MethodCall, result: MethodChannel.Result) {
        val ids = (call.arguments as? List<*>)?.filterIsInstance<String>()?.toSet() ?: emptySet()
        val store = getSharedPreferences(FeatureLauncherWidgetProvider.ACTION_QUEUE_STORE, Context.MODE_PRIVATE)
        val current = JSONArray(store.getString("pending", "[]") ?: "[]")
        val remaining = JSONArray()
        for (index in 0 until current.length()) {
            val action = current.optJSONObject(index) ?: continue
            if (action.optString("id") !in ids) remaining.put(action)
        }
        store.edit().putString("pending", remaining.toString()).commit()
        result.success(null)
    }

    private fun JSONObject.toMap(): Map<String, Any?> = buildMap {
        val keys = keys()
        while (keys.hasNext()) {
            val key = keys.next()
            put(key, this@toMap.get(key))
        }
    }

    companion object {
        const val OPEN_WIDGET_ROUTE = "com.azkar.azkar.OPEN_WIDGET_ROUTE"
        const val EXTRA_WIDGET_ROUTE = "widget_route"
        private const val HOME_WIDGET_CHANNEL = "azkar/feature_widgets"
    }

}
