package com.zikray.device;

import android.app.NotificationManager;
import android.content.ActivityNotFoundException;
import android.content.Context;
import android.content.Intent;
import android.media.AudioManager;
import android.net.Uri;
import android.provider.Settings;
import androidx.annotation.NonNull;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public class DevicePlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private MethodChannel channel;
    private EventChannel compass;
    private MethodChannel audio;
    private EventChannel playback;
    private AudioPlayer player;
    private Context context;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        context = binding.getApplicationContext();
        channel = new MethodChannel(binding.getBinaryMessenger(), "zikray/device");
        channel.setMethodCallHandler(this);
        compass = new EventChannel(binding.getBinaryMessenger(), "zikray/compass");
        compass.setStreamHandler(new Compass(context));
        player = new AudioPlayer(context);
        audio = new MethodChannel(binding.getBinaryMessenger(), "zikray/audio");
        audio.setMethodCallHandler(player);
        playback = new EventChannel(binding.getBinaryMessenger(), "zikray/playback");
        playback.setStreamHandler(player);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        compass.setStreamHandler(null);
        audio.setMethodCallHandler(null);
        playback.setStreamHandler(null);
        player.release();
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "isBusy":
                result.success(isBusy());
                break;
            case "isInCall":
                result.success(isInCall());
                break;
            case "openApp":
                Intent intent = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
                context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                result.success(null);
                break;
            case "hushRecitation":
                PlayerService.pause();
                VoiceService.hush(context);
                result.success(null);
                break;
            case "sayZikr":
                result.success(VoiceService.sayZikr(
                        context, call.argument("recording"), call.argument("title"), call.argument("text")));
                break;
            case "sayAdhan":
                result.success(VoiceService.sayAdhan(context, call.argument("prayer"), call.argument("title")));
                break;
            case "showAlarmVolume":
                context.getSystemService(AudioManager.class).adjustStreamVolume(
                        AudioManager.STREAM_ALARM, AudioManager.ADJUST_SAME, AudioManager.FLAG_SHOW_UI);
                result.success(null);
                break;
            case "openAppSettings":
                context.startActivity(new Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", context.getPackageName(), null))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                result.success(null);
                break;
            case "hushVoice":
                VoiceService.hush(context);
                result.success(null);
                break;
            case "openMap":
                result.success(openMap(call.arguments()));
                break;
            default:
                result.notImplemented();
        }
    }

    /** In the maps app, or on the web when there is none. */
    private boolean openMap(String query) {
        String q = Uri.encode(query);
        for (String uri : new String[] {"geo:0,0?q=" + q, "https://www.google.com/maps/search/?api=1&query=" + q}) {
            try {
                context.startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(uri)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                return true;
            } catch (ActivityNotFoundException e) {
                // The next one may open.
            }
        }
        return false;
    }

    private boolean isInCall() {
        return context.getSystemService(AudioManager.class).getMode() != AudioManager.MODE_NORMAL;
    }

    private boolean isBusy() {
        AudioManager audio = context.getSystemService(AudioManager.class);
        NotificationManager notifications = context.getSystemService(NotificationManager.class);
        int filter = notifications.getCurrentInterruptionFilter();
        return audio.getRingerMode() != AudioManager.RINGER_MODE_NORMAL
                || isInCall()
                || filter > NotificationManager.INTERRUPTION_FILTER_ALL
                || PlayerService.isPlaying();
    }
}
