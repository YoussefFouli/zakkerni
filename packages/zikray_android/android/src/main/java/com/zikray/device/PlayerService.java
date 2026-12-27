package com.zikray.device;

import android.app.PendingIntent;
import android.content.Intent;
import androidx.annotation.NonNull;
import androidx.media3.common.AudioAttributes;
import androidx.media3.common.C;
import androidx.media3.exoplayer.ExoPlayer;
import androidx.media3.session.MediaSession;
import androidx.media3.session.MediaSessionService;

/** Plays recitations and radio, and keeps playing once the app is left. */
public class PlayerService extends MediaSessionService {
    private static PlayerService running;
    private MediaSession session;

    static boolean isRunning() {
        return running != null;
    }

    static boolean isPlaying() {
        return running != null && running.session.getPlayer().isPlaying();
    }

    static void pause() {
        if (running != null) running.session.getPlayer().pause();
    }

    @Override
    public void onCreate() {
        super.onCreate();
        AudioAttributes speech = new AudioAttributes.Builder()
                .setUsage(C.USAGE_MEDIA)
                .setContentType(C.AUDIO_CONTENT_TYPE_SPEECH)
                .build();
        ExoPlayer player = new ExoPlayer.Builder(this)
                .setAudioAttributes(speech, true)
                .setHandleAudioBecomingNoisy(true)
                .setWakeMode(C.WAKE_MODE_NETWORK)
                .build();
        Intent app = getPackageManager().getLaunchIntentForPackage(getPackageName());
        session = new MediaSession.Builder(this, player)
                .setSessionActivity(PendingIntent.getActivity(this, 0, app, PendingIntent.FLAG_IMMUTABLE))
                .build();
        running = this;
    }

    @Override
    public MediaSession onGetSession(@NonNull MediaSession.ControllerInfo controller) {
        return session;
    }

    @Override
    public void onDestroy() {
        running = null;
        session.getPlayer().release();
        session.release();
        super.onDestroy();
    }
}
