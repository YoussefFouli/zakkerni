package com.zikray.device;

import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.media.AudioAttributes;
import android.media.AudioManager;
import android.media.MediaPlayer;
import android.os.IBinder;
import android.os.PowerManager;
import androidx.core.app.NotificationChannelCompat;
import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;
import androidx.core.app.ServiceCompat;
import androidx.core.content.ContextCompat;

/**
 * Says a recorded zikr, or the adhan, while nobody holds the phone. A service, so that the longer ones
 * are not cut when the phone goes back to sleep. A zikr has the volume of notifications, the adhan that
 * of alarms, which a silent phone still plays. As the sound of a notification it would depend on what
 * the maker of the phone allows new apps.
 */
public class VoiceService extends Service {
    /** The app's own notice: the next one takes its place. */
    private static final int NOTICE = 1;

    /** Next to the call to the prayer, only while the adhan is on. */
    private static final int ADHAN_NOTICE = 4;

    private static final String STOP = "stop";
    private MediaPlayer player;
    private AudioManager.OnAudioFocusChangeListener others;

    static boolean sayAdhan(Context context, String prayer, String title) {
        return start(context, new Intent(context, VoiceService.class)
                .putExtra("adhan", true)
                .putExtra("sound", "adhan_" + prayer)
                .putExtra("title", title));
    }

    static boolean sayZikr(Context context, int recording, String title, String text) {
        Intent zikr = new Intent(context, VoiceService.class)
                .putExtra("sound", "zikr_" + recording)
                .putExtra("title", title)
                .putExtra("text", text);
        // Only shown to someone in the middle of a film.
        if (context.getSystemService(AudioManager.class).isMusicActive()) {
            context.getSystemService(NotificationManager.class).notify(NOTICE, notice(context, zikr, false));
            return true;
        }
        return start(context, zikr);
    }

    /** False when Android does not let the app speak from the background now. */
    private static boolean start(Context context, Intent intent) {
        try {
            ContextCompat.startForegroundService(context, intent);
            return true;
        } catch (IllegalStateException e) {
            return false;
        }
    }

    static void hush(Context context) {
        context.stopService(new Intent(context, VoiceService.class));
    }

    @SuppressWarnings("deprecation") // The newer way to ask for the focus needs Android 8.
    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        if (STOP.equals(intent.getAction())) {
            stopSelf();
            return START_NOT_STICKY;
        }
        boolean adhan = intent.getBooleanExtra("adhan", false);
        startForeground(adhan ? ADHAN_NOTICE : NOTICE, adhan ? adhanNotice(intent) : notice(this, intent, true));
        if (player != null) player.release();
        int sound = getResources().getIdentifier(intent.getStringExtra("sound"), "raw", getPackageName());
        AudioAttributes loudness = new AudioAttributes.Builder()
                .setUsage(adhan ? AudioAttributes.USAGE_ALARM : AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build();
        player = MediaPlayer.create(this, sound, loudness, AudioManager.AUDIO_SESSION_ID_GENERATE);
        if (player == null) {
            finish(intent);
            return START_NOT_STICKY;
        }
        player.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK);
        player.setOnCompletionListener(done -> finish(intent));
        // Gives way to a call, or to a surah that is started meanwhile.
        AudioManager audio = getSystemService(AudioManager.class);
        audio.abandonAudioFocus(others);
        others = change -> {
            boolean gone = change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT;
            if (gone) finish(intent);
        };
        audio.requestAudioFocus(
                others,
                adhan ? AudioManager.STREAM_ALARM : AudioManager.STREAM_NOTIFICATION,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT);
        player.start();
        return START_NOT_STICKY;
    }

    /** A zikr stays on the screen to be read. */
    private void finish(Intent intent) {
        if (!intent.getBooleanExtra("adhan", false)) {
            startForeground(NOTICE, notice(this, intent, false));
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_DETACH);
        }
        stopSelf();
    }

    private Notification adhanNotice(Intent intent) {
        NotificationManagerCompat.from(this).createNotificationChannel(
                new NotificationChannelCompat.Builder("adhan", NotificationManagerCompat.IMPORTANCE_DEFAULT)
                        .setName("الأذان وهو شغال")
                        .build());
        PendingIntent stop = stop(this);
        return new NotificationCompat.Builder(this, "adhan")
                .setSmallIcon(icon(this))
                .setContentTitle(intent.getStringExtra("title"))
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .setSilent(true)
                .addAction(0, "وقّف", stop)
                .setDeleteIntent(stop)
                .build();
    }

    private static PendingIntent stop(Context context) {
        return PendingIntent.getService(
                context, 0, new Intent(context, VoiceService.class).setAction(STOP), PendingIntent.FLAG_IMMUTABLE);
    }

    private static int icon(Context context) {
        return context.getResources().getIdentifier("ic_stat_zikray", "drawable", context.getPackageName());
    }

    private static Notification notice(Context context, Intent intent, boolean speaking) {
        NotificationManagerCompat.from(context).createNotificationChannel(
                new NotificationChannelCompat.Builder("adhkar", NotificationManagerCompat.IMPORTANCE_DEFAULT)
                        .setName("الأذكار")
                        .build());
        String text = intent.getStringExtra("text");
        Intent app = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
        NotificationCompat.Builder notice = new NotificationCompat.Builder(context, "adhkar")
                .setSmallIcon(icon(context))
                .setContentTitle(intent.getStringExtra("title"))
                .setContentText(text)
                .setStyle(new NotificationCompat.BigTextStyle().bigText(text))
                .setContentIntent(PendingIntent.getActivity(context, 0, app, PendingIntent.FLAG_IMMUTABLE))
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .setAutoCancel(true)
                .setSilent(true);
        if (speaking) {
            PendingIntent stop = stop(context);
            notice.addAction(0, "وقّف", stop).setDeleteIntent(stop);
        }
        return notice.build();
    }

    @SuppressWarnings("deprecation")
    @Override
    public void onDestroy() {
        getSystemService(AudioManager.class).abandonAudioFocus(others);
        if (player != null) player.release();
        super.onDestroy();
    }

    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}
