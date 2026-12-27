import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zikray/adhkar.dart';
import 'package:zikray/cloud.dart';
import 'package:zikray/diary.dart';
import 'package:zikray/mushaf.dart';
import 'package:zikray/prayers.dart';
import 'package:zikray/reciters.dart';
import 'package:zikray/zikray.dart';
import 'package:zikray_android/zikray_android.dart';
import 'package:timezone/data/latest_10y.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

class MockAudio extends Mock implements QuranAudio {}

const files = {
  1: 'https://a.example/1.mp3',
  112: 'https://a.example/112.mp3',
  114: 'https://a.example/114.mp3',
};
const times = [
  (verse: 1, from: Duration.zero, to: Duration(seconds: 2)),
  (verse: 2, from: Duration(seconds: 2), to: Duration(seconds: 4)),
];

/// Needs a fallback value for [Reciter].
MockAudio quranAudio() {
  registerFallbackValue((surah: 1, from: 1, to: 1));
  final source = MockAudio();
  when(() => source.files(any())).thenAnswer((_) async => files);
  when(() => source.verseTimes(any(), any())).thenAnswer((_) async => times);
  when(source.moreReciters).thenAnswer((_) async => const []);
  when(source.stations).thenAnswer((_) async => const []);
  when(() => source.tafsir(any(), any())).thenAnswer((_) async => 'المعنى');
  when(() => source.tafsirOf(any())).thenAnswer((i) async {
    final part = i.positionalArguments.single as Part;
    return [(verses: part, text: 'معنى الآيات')];
  });
  return source;
}

/// Remembers what it was asked and says what it is told to.
class FakePlayer implements AudioPlayer {
  final _playback = StreamController<Playback?>.broadcast();
  final asked = <String>[];
  List<Track>? tracks;
  int? start;
  Duration? from;

  bool get isHeard => _playback.hasListener;

  /// Says it and waits until it is heard. In a widget test, where nothing moves
  /// without a pump, use [say].
  Future<void> report(
    String id, {
    required int at,
    bool playing = true,
    bool failed = false,
  }) {
    say(id, at: at, playing: playing, failed: failed);
    return pumpEventQueue();
  }

  /// [at] in seconds.
  void say(
    String id, {
    required int at,
    bool playing = true,
    bool loading = false,
    bool failed = false,
  }) => _playback.add((
    id: id,
    title: 'سورة',
    artist: 'قارئ',
    playing: playing,
    loading: loading,
    failed: failed,
    position: Duration(seconds: at),
  ));

  Future<void> silence() {
    _playback.add(null);
    return pumpEventQueue();
  }

  @override
  Stream<Playback?> get playback => _playback.stream;

  @override
  Future<void> play(
    List<Track> tracks, {
    int start = 0,
    Duration from = Duration.zero,
  }) async {
    this.tracks = tracks;
    this.start = start;
    this.from = from;
  }

  @override
  Future<void> pause() async => asked.add('pause');
  @override
  Future<void> resume() async => asked.add('resume');
  @override
  Future<void> next() async => asked.add('next');
  @override
  Future<void> previous() async => asked.add('previous');
  @override
  Future<void> stop() async => asked.add('stop');
}

class MockSpeaker extends Mock implements Speaker {}

MockSpeaker quietSpeaker() {
  final speaker = MockSpeaker();
  when(() => speaker.say(any())).thenAnswer((_) async {});
  when(speaker.stop).thenAnswer((_) async {});
  return speaker;
}

void setUpZones() => zones.initializeTimeZones();

/// Wednesday 23 December 2026 unless told otherwise, Cairo time.
tz.TZDateTime cairo(int hour, int minute, {int day = 23, int month = 12}) =>
    tz.TZDateTime(cities.first.location, 2026, month, day, hour, minute);

Adhkar realAdhkar() => {
  for (final p in Period.values)
    p: parseAdhkar(File('assets/adhkar/${p.name}.txt').readAsStringSync()),
};

/// Installed long before the days under test.
Diary memoryDiary() => Diary(null, clock: () => 0);

Slot slotOf(Prayer p, {int day = 23}) => PrayerClock(
  cities.first,
).day(cairo(12, 0, day: day)).firstWhere((s) => s.prayer == p);

/// Isha in Cairo in 2027, when Ramadan 1448 runs from 8 February to 8 March.
Slot ishaIn2027(int month, int day) => PrayerClock(
  cities.first,
).day(tz.TZDateTime(cities.first.location, 2027, month, day, 12)).last;

/// A cloud account that lives in memory.
class FakeBox implements CloudBox {
  String? stored;
  bool accepts = true;
  String account = 'user@example.com';
  Exception? error;
  Completer<void>? gate;
  int exchanges = 0;

  @override
  String? email;

  @override
  String? get id => email;

  @override
  Future<bool> signIn() async {
    if (error case final e?) throw e;
    if (accepts) email = account;
    return accepts;
  }

  @override
  Future<void> signOut() async => email = null;

  @override
  Future<void> exchange(String Function(String? stored) merge) async {
    exchanges++;
    await gate?.future;
    if (error case final e?) throw e;
    stored = merge(stored);
  }

  @override
  Future<void> erase() async {
    if (error case final e?) throw e;
    stored = email = null;
  }
}
