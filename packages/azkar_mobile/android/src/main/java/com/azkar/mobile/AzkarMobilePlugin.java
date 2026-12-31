package com.azkar.mobile;

import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import java.util.Map;
import org.json.JSONObject;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public final class AzkarMobilePlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private Context context;
    private MethodChannel channel;
    private SharedPreferences prayer;
    private SharedPreferences remembrance;
    private SharedPreferences state;

    @Override public void onAttachedToEngine(FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        prayer = context.getSharedPreferences("azkar_prayer_widget", Context.MODE_PRIVATE);
        remembrance = context.getSharedPreferences("azkar_remembrance_widget", Context.MODE_PRIVATE);
        state = context.getSharedPreferences("azkar_mobile_state", Context.MODE_PRIVATE);
        channel = new MethodChannel(binding.getBinaryMessenger(), "azkar/home_widget");
        channel.setMethodCallHandler(this);
    }

    private ComponentName provider(boolean content) {
        return new ComponentName(context.getPackageName(), context.getPackageName() +
            (content ? ".RemembranceWidgetProvider" : ".PrayerWidgetProvider"));
    }

    private void refresh(boolean content) {
        // يعاد رسم السماء عند وصول تقويم جديد حتى إذا لم تُثبّت ودجت الصلاة.
        if (!content) {
            ComponentName sky = new ComponentName(context.getPackageName(), context.getPackageName()+".RamadanWidgetProvider");
            int[] widgets = AppWidgetManager.getInstance(context).getAppWidgetIds(sky);
            if (widgets.length > 0) context.sendBroadcast(new Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                .setComponent(sky).putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, widgets));
        }
        if(content) {
            ComponentName daily=new ComponentName(context.getPackageName(),context.getPackageName()+".DailyAdhkarWidgetProvider");
            int[] instances=AppWidgetManager.getInstance(context).getAppWidgetIds(daily);
            if(instances.length>0) context.sendBroadcast(new Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                .setComponent(daily).putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS,instances));
        }
        ComponentName component = provider(content);
        int[] ids = AppWidgetManager.getInstance(context).getAppWidgetIds(component);
        if (ids.length == 0) return;
        context.sendBroadcast(new Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
            .setComponent(component).putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids));
    }

    @Override public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        switch (call.method) {
            case "deviceZone": result.success(java.util.TimeZone.getDefault().getID()); return;
            case "nextWirdCount":
                state.edit().putInt("wird_count", (Integer) call.arguments).apply();
                result.success(null); return;
            case "recordPrayerResponse": {
                try {
                    JSONObject event = new JSONObject((String)call.arguments);
                    String active = context.getSharedPreferences("azkar_feature_widgets",0).getString("active_namespace",null);
                    if (active==null || !active.equals(event.getString("owner"))) { result.success(null); return; }
                    SharedPreferences queue = context.getSharedPreferences("azkar_tasbeeh_widget_actions",0);
                    String occurrence = event.getString("occurrence");
                    String key = "response:"+occurrence;
                    boolean snooze = event.getBoolean("snoozed");
                    String previous = queue.getString(key,"");
                    if (!occurrence.matches("[a-f0-9]{64}") || previous.equals("done") || (snooze && !previous.isEmpty())) {
                        result.success(null); return;
                    }
                    org.json.JSONArray events = new org.json.JSONArray(queue.getString("pending","[]"));
                    events.put(event);
                    String actionId = event.getString("id");
                    boolean saved = queue.edit().putString("pending",events.toString()).putString(key,snooze?"retry":"done").putString("last_action",actionId).commit();
                    if (!saved) { result.error("save_failed","Could not persist prayer response",null); return; }
                    ComponentName target = new ComponentName(context.getPackageName(), context.getPackageName()+".DailyWorshipWidgetProvider");
                    int[] ids=AppWidgetManager.getInstance(context).getAppWidgetIds(target);
                    if(ids.length>0) context.sendBroadcast(new Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).setComponent(target).putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS,ids));
                    result.success(state.getInt("wird_count",7));
                } catch (org.json.JSONException ex) { result.error("invalid_response","Invalid prayer response",null); }
                return;
            }
            case "selectRemembranceAccount": {
                String account = (String) call.arguments;
                if (account != null && !account.matches("[a-f0-9]{24}")) {
                    result.error("invalid_account", "Invalid widget account.", null); return;
                }
                String previous = remembrance.getString("active_account", null);
                if (account == null || !account.equals(previous)) {
                    remembrance.edit().clear().putString("active_account", account).apply();
                    refresh(true);
                }
                result.success(null); return;
            }
            case "selectLocation": {
                String selection = (String) call.arguments;
                if (selection == null) { result.error("invalid_selection", "Location is required.", null); return; }
                if (!selection.equals(prayer.getString("selection", null))) {
                    prayer.edit().clear().putString("selection", selection).apply();
                    refresh(false);
                }
                result.success(null); return;
            }
            case "setBackgroundGeneration":
                state.edit().putString("generation", (String)call.arguments).apply();
                result.success(null); return;
            case "updateBackground": {
                Map<?, ?> arguments = (Map<?, ?>) call.arguments;
                if (arguments == null || !(arguments.get("generation") instanceof String) || !arguments.get("generation").equals(state.getString("generation", null))) {
                    result.success(null); return;
                }
                prayer.edit().putString("calendar", (String)arguments.get("calendar")).apply();
                refresh(false);
                result.success(null); return;
            }
            case "update":
            case "updateRemembrance": {
                String payload = (String)call.arguments;
                if (payload == null || payload.length() > 300000) {
                    result.error("invalid_payload", "Invalid widget data.", null); return;
                }
                boolean content = call.method.equals("updateRemembrance");
                if (content) {
                    try {
                        JSONObject json = new JSONObject(payload);
                        String account = remembrance.getString("active_account", null);
                        if (account == null || json.optInt("version") != 2 ||
                            !account.equals(json.optString("accountFingerprint"))) {
                            result.success(null); return;
                        }
                    } catch (Exception error) {
                        result.error("invalid_payload", "Invalid widget data.", null); return;
                    }
                }
                (content ? remembrance : prayer).edit().putString(content ? "content" : "calendar", payload).apply();
                refresh(content);
                result.success(null); return;
            }
            case "clearPrayer":
                prayer.edit().clear().apply(); state.edit().clear().apply();
                refresh(false); result.success(null); return;
            case "clear":
                prayer.edit().clear().apply(); remembrance.edit().clear().apply(); state.edit().clear().apply();
                refresh(false); refresh(true); result.success(null); return;
            case "requestPin":
            case "requestPinRemembrance": {
                AppWidgetManager manager = AppWidgetManager.getInstance(context);
                boolean supported = Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported();
                result.success(supported && manager.requestPinAppWidget(provider(call.method.equals("requestPinRemembrance")), null, null));
                return;
            }
            default: result.notImplemented();
        }
    }
    @Override public void onDetachedFromEngine(FlutterPluginBinding binding) { channel.setMethodCallHandler(null); }
}
