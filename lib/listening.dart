import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:zikray_android/zikray_android.dart';

import 'diary.dart';
import 'mushaf.dart';
import 'reciters.dart';

/// The recitation or the radio that is on, for every page that shows it.
class Listening extends ChangeNotifier {
  Listening(this.diary, this.source, this._player) {
    _playback = _player.playback.listen(_onPlayback);
  }

  final Diary diary;
  final QuranAudio source;
  final AudioPlayer _player;
  late final StreamSubscription<Playback?> _playback;

  /// Null while nothing is on.
  Playback? now;

  /// Between asking for a recitation and hearing it.
  bool preparing = false;
  bool _failed = false;
  bool get failed => _failed || (now?.failed ?? false);

  var _times = const <VerseTime>[];
  String? _timesOf;

  Reciter get reciter {
    final saved = diary['set.reciter'];
    if (saved == null) return quranComReciters.first;
    try {
      return Reciter.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } on Object {
      return quranComReciters.first;
    }
  }

  /// The surah being recited, null for the radio.
  int? get surah => switch (now?.id.split('/')) {
    [_, final surah] => int.tryParse(surah),
    _ => null,
  };

  /// The verse being recited, when the reciter's files tell.
  int? get verse {
    final at = now?.position;
    if (at == null || _timesOf != now?.id) return null;
    return _times.where((t) => t.from <= at && at < t.to).firstOrNull?.verse;
  }

  void _onPlayback(Playback? p) {
    final before = (now?.id, now?.playing, now?.loading, failed, verse);
    now = p;
    if (p != null) {
      preparing = false;
      if (p.playing) _failed = false;
    }
    if (p != null && p.id != _timesOf) unawaited(_loadTimes(p.id));
    // The position comes twice a second and mostly changes nothing on screen.
    if (before != (p?.id, p?.playing, p?.loading, failed, verse)) {
      notifyListeners();
    }
  }

  Future<void> _loadTimes(String id) async {
    _timesOf = id;
    _times = const [];
    final [reciterId, ...rest] = id.split('/');
    final of = quranComReciters.where((r) => r.id == reciterId).firstOrNull;
    if (of == null || rest.isEmpty) return;
    try {
      final times = await source.verseTimes(of, int.parse(rest.first));
      if (_timesOf != id) return;
      _times = times;
      notifyListeners();
    } on Exception catch (e) {
      // Only the highlight is lost. The next surah tries again.
      debugPrint('Verse times: $e');
    }
  }

  /// Recites from [verse] on, surah after surah.
  Future<void> recite(int surah, {int verse = 1}) => _run(() async {
    final reciter = this.reciter;
    final files = await source.files(reciter);
    if (!files.containsKey(surah)) throw FormatException('No surah $surah');
    var from = Duration.zero;
    if (verse > 1) {
      final times = await source.verseTimes(reciter, surah);
      from = times.where((t) => t.verse == verse).firstOrNull?.from ?? from;
    }
    await _player.play(
      [
        for (final MapEntry(key: s, value: url) in files.entries)
          (
            id: '${reciter.id}/$s',
            url: url,
            title: 'سورة ${surahName(s)}',
            artist: reciter.name,
          ),
      ],
      start: files.keys.toList().indexOf(surah),
      from: from,
    );
  });

  Future<void> tuneTo(Station station) => _run(
    () => _player.play([
      (
        id: station.url,
        url: station.url,
        title: station.name,
        artist: 'راديو القرآن',
      ),
    ]),
  );

  /// Starts over with the new voice when a surah is on.
  Future<void> choose(Reciter reciter) async {
    diary.put('set.reciter', jsonEncode(reciter.toJson()));
    notifyListeners();
    final (s, v) = (surah, verse);
    if (s != null && reciter.has(s)) await recite(s, verse: v ?? 1);
  }

  Future<void> toggle() =>
      now?.playing ?? false ? _player.pause() : _player.resume();
  Future<void> next() => _player.next();
  Future<void> previous() => _player.previous();

  Future<void> stop() async {
    _failed = false;
    await _player.stop();
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() job) async {
    if (preparing) return;
    preparing = true;
    _failed = false;
    notifyListeners();
    try {
      await job();
    } on Exception catch (e) {
      debugPrint('Listening: $e');
      _failed = true;
    }
    preparing = false;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_playback.cancel());
    super.dispose();
  }
}
