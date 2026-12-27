import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../zikray.dart';

/// Longer than the longest zikr. A voice that is still downloading may never
/// report that it finished, and the alarm would wait for it forever.
const longestSpeech = Duration(seconds: 50);

/// The device's own Arabic voice. Without one, only the chime is heard.
class VoiceSpeaker implements Speaker {
  VoiceSpeaker({this.chime = true});

  /// Off on Android, where the notification already makes a sound.
  final bool chime;
  final _tts = FlutterTts();
  Future<bool>? _ready;
  var _turn = 0;

  Future<bool> _prepare() async {
    final languages = (await _tts.getLanguages as List).cast<String>();
    final arabic = languages.where((l) => l.startsWith('ar'));
    if (arabic.isEmpty) return false;
    await _tts.setLanguage(
      arabic.firstWhere((l) => l.endsWith('EG'), orElse: () => arabic.first),
    );
    await _tts.awaitSpeakCompletion(true);
    return true;
  }

  @override
  Future<void> say(String? text) async {
    final turn = ++_turn;
    if (chime) await SystemSound.play(SystemSoundType.alert);
    if (text == null) return;
    // The chime rings for almost two seconds and would drown the first words.
    await Future<void>.delayed(const Duration(seconds: 2));
    if (turn != _turn) return;
    await _speak(text).timeout(longestSpeech, onTimeout: stop);
  }

  Future<void> _speak(String text) async {
    if (await (_ready ??= _prepare())) await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    _turn++;
    await _tts.stop();
  }
}
