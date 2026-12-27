package com.zikray.device;

import android.content.ComponentName;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import androidx.annotation.NonNull;
import androidx.media3.common.MediaItem;
import androidx.media3.common.MediaMetadata;
import androidx.media3.common.Player;
import androidx.media3.session.MediaController;
import androidx.media3.session.SessionToken;
import com.google.common.util.concurrent.ListenableFuture;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ExecutionException;
import java.util.function.Consumer;

/** The app's remote control of {@link PlayerService}. */
class AudioPlayer implements MethodChannel.MethodCallHandler, EventChannel.StreamHandler, Player.Listener {
    private static final int POSITION_EVERY_MS = 500;

    private final Context context;
    private final Handler main = new Handler(Looper.getMainLooper());
    private ListenableFuture<MediaController> connection;
    private MediaController player;
    private EventChannel.EventSink sink;

    AudioPlayer(Context context) {
        this.context = context;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        if (!call.method.equals("play") && !PlayerService.isRunning()) {
            result.success(null);
            return;
        }
        connect(player -> {
            switch (call.method) {
                case "play":
                    player.setMediaItems(items(call), call.<Integer>argument("start"),
                            call.<Number>argument("position").longValue());
                    player.prepare();
                    player.play();
                    break;
                case "pause":
                    player.pause();
                    break;
                case "resume":
                    // After an error the player waits to be prepared again.
                    player.prepare();
                    player.play();
                    break;
                case "next":
                    player.seekToNextMediaItem();
                    break;
                case "previous":
                    player.seekToPreviousMediaItem();
                    break;
                case "stop":
                    player.stop();
                    player.clearMediaItems();
                    break;
                default:
                    result.notImplemented();
                    return;
            }
            result.success(null);
        }, error -> result.error("audio", error.getMessage(), null));
    }

    private static List<MediaItem> items(MethodCall call) {
        List<MediaItem> items = new ArrayList<>();
        for (Map<String, String> item : call.<List<Map<String, String>>>argument("items")) {
            items.add(new MediaItem.Builder()
                    .setMediaId(item.get("id"))
                    .setUri(item.get("url"))
                    .setMediaMetadata(new MediaMetadata.Builder()
                            .setTitle(item.get("title"))
                            .setArtist(item.get("artist"))
                            .build())
                    .build());
        }
        return items;
    }

    private void connect(Consumer<MediaController> then, Consumer<Exception> failed) {
        if (connection == null) {
            SessionToken token = new SessionToken(context, new ComponentName(context, PlayerService.class));
            connection = new MediaController.Builder(context, token)
                    .setListener(new MediaController.Listener() {
                        @Override
                        public void onDisconnected(@NonNull MediaController controller) {
                            release();
                            publish();
                        }
                    })
                    .buildAsync();
        }
        ListenableFuture<MediaController> asked = connection;
        asked.addListener(() -> {
            try {
                if (player == null) {
                    player = asked.get();
                    player.addListener(this);
                }
                then.accept(player);
            } catch (ExecutionException | InterruptedException e) {
                connection = null;
                failed.accept(e);
            }
        }, main::post);
    }

    void release() {
        main.removeCallbacksAndMessages(null);
        if (connection != null) MediaController.releaseFuture(connection);
        connection = null;
        player = null;
    }

    @Override
    public void onEvents(@NonNull Player player, @NonNull Player.Events events) {
        publish();
    }

    private final Runnable tick = this::publish;

    private void publish() {
        main.removeCallbacks(tick);
        if (sink == null) return;
        MediaItem item = player == null ? null : player.getCurrentMediaItem();
        if (item == null) {
            sink.success(null);
            return;
        }
        Map<String, Object> state = new HashMap<>();
        state.put("id", item.mediaId);
        state.put("title", String.valueOf(item.mediaMetadata.title));
        state.put("artist", String.valueOf(item.mediaMetadata.artist));
        state.put("playing", player.isPlaying());
        state.put("loading", player.getPlayWhenReady() && player.getPlaybackState() == Player.STATE_BUFFERING);
        state.put("failed", player.getPlayerError() != null);
        state.put("position", player.getCurrentPosition());
        sink.success(state);
        if (player.isPlaying()) main.postDelayed(tick, POSITION_EVERY_MS);
    }

    @Override
    public void onListen(Object arguments, EventChannel.EventSink events) {
        sink = events;
        // The app may come back to a recitation that never stopped.
        if (PlayerService.isRunning()) connect(player -> publish(), error -> publish());
    }

    @Override
    public void onCancel(Object arguments) {
        sink = null;
    }
}
