import 'package:flutter/services.dart';

const _channel = MethodChannel('zikray/device');

/// Silent, Do Not Disturb, or in a call.
Future<bool> phoneIsBusy() async =>
    await _channel.invokeMethod<bool>('isBusy') ?? false;

/// A call of any kind, also one that is still ringing.
Future<bool> phoneIsInCall() async =>
    await _channel.invokeMethod<bool>('isInCall') ?? false;

/// Brings the app to the front, also from the floating robot.
Future<void> openApp() => _channel.invokeMethod('openApp');

/// Where the top of the screen points, in degrees clockwise from true north.
/// Ends at once on a phone without a compass.
Stream<double> compass({required double latitude, required double longitude}) =>
    const EventChannel('zikray/compass').receiveBroadcastStream({
      'latitude': latitude,
      'longitude': longitude,
    }).cast<double>();

/// Stops whatever the app is saying for something that must be heard, like the
/// adhan.
Future<void> hushRecitation() => _channel.invokeMethod('hushRecitation');

/// Says the zikr recorded as `res/raw/zikr_[recording]` and shows its notice.
/// Shows it in silence while another app is playing. Does neither, and says
/// false, when Android does not allow it.
Future<bool> sayZikr(
  int recording, {
  required String title,
  required String text,
}) async =>
    await _channel.invokeMethod<bool>('sayZikr', {
      'recording': recording,
      'title': title,
      'text': text,
    }) ??
    false;

/// Plays `res/raw/adhan_[prayer]` as loud as alarms are, also on a silent phone.
/// False when Android does not allow it.
Future<bool> sayAdhan(String prayer, {required String title}) async =>
    await _channel.invokeMethod<bool>('sayAdhan', {
      'prayer': prayer,
      'title': title,
    }) ??
    false;

/// Stops a zikr or the adhan.
Future<void> hushVoice() => _channel.invokeMethod('hushVoice');

/// Lets the user see, and move, how loud alarms are.
Future<void> showAlarmVolume() => _channel.invokeMethod('showAlarmVolume');

/// What the phone lets this app do, like running in the background.
Future<void> openAppSettings() => _channel.invokeMethod('openAppSettings');

/// Searches the maps app. False when nothing on the phone can show a map.
Future<bool> openMap(String query) async =>
    await _channel.invokeMethod<bool>('openMap', query) ?? false;

typedef Track = ({String id, String url, String title, String artist});

/// The [Track] that is on, and how far it got.
typedef Playback = ({
  String id,
  String title,
  String artist,
  bool playing,
  bool loading,
  bool failed,
  Duration position,
});

/// Plays from the internet, also in the background, with the system's controls.
class AudioPlayer {
  static const _calls = MethodChannel('zikray/audio');
  static const _events = EventChannel('zikray/playback');

  /// Null while nothing is loaded.
  Stream<Playback?> get playback =>
      _events.receiveBroadcastStream().map((event) {
        if (event is! Map) return null;
        return (
          id: event['id'] as String,
          title: event['title'] as String,
          artist: event['artist'] as String,
          playing: event['playing'] as bool,
          loading: event['loading'] as bool,
          failed: event['failed'] as bool,
          position: Duration(milliseconds: event['position'] as int),
        );
      });

  Future<void> play(
    List<Track> tracks, {
    int start = 0,
    Duration from = Duration.zero,
  }) => _calls.invokeMethod('play', {
    'items': [
      for (final t in tracks)
        {'id': t.id, 'url': t.url, 'title': t.title, 'artist': t.artist},
    ],
    'start': start,
    'position': from.inMilliseconds,
  });

  Future<void> pause() => _calls.invokeMethod('pause');
  Future<void> resume() => _calls.invokeMethod('resume');
  Future<void> next() => _calls.invokeMethod('next');
  Future<void> previous() => _calls.invokeMethod('previous');
  Future<void> stop() => _calls.invokeMethod('stop');
}
