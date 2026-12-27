import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zikray/diary.dart';
import 'package:zikray/listening.dart';
import 'package:zikray/reciters.dart';

import 'helpers.dart';

void main() {
  late Diary diary;
  late FakePlayer player;
  late MockAudio source;
  late Listening listening;
  final afasy = quranComReciters.first;
  const partial = Reciter(
    'm1',
    'أحمد',
    server: 'https://cdn.example/',
    surahs: [1, 2],
  );

  setUpAll(() => registerFallbackValue(afasy));
  setUp(() {
    diary = memoryDiary();
    player = FakePlayer();
    source = quranAudio();
    listening = Listening(diary, source, player);
  });
  tearDown(() => listening.dispose());

  test(
    'a recitation starts at its verse and goes on to the next surahs',
    () async {
      // Act
      await listening.recite(112, verse: 2);

      // Assert
      expect(player.tracks!.map((t) => t.id), ['7/1', '7/112', '7/114']);
      expect(player.start, 1);
      expect(player.from, const Duration(seconds: 2));
      expect(player.tracks![1], (
        id: '7/112',
        url: 'https://a.example/112.mp3',
        title: 'سورة الإخلاص',
        artist: 'مشاري راشد العفاسي',
      ));
      expect((listening.preparing, listening.failed), (false, false));
    },
  );

  test('from the first verse the times are not needed', () async {
    // Act
    await listening.recite(112);

    // Assert
    expect(player.from, Duration.zero);
    verifyNever(() => source.verseTimes(any(), any()));
  });

  test(
    'a surah the reciter does not have is a failure, not another surah',
    () async {
      // Act
      await listening.recite(50);

      // Assert
      expect(player.tracks, isNull);
      expect((listening.preparing, listening.failed), (false, true));
    },
  );

  test('offline it fails, and the next try clears that', () async {
    // Arrange
    when(() => source.files(any())).thenThrow(Exception('offline'));

    // Act
    await listening.recite(112);
    final offline = (listening.failed, player.tracks);
    when(() => source.files(any())).thenAnswer((_) async => files);
    await listening.recite(112);

    // Assert
    expect(offline, (true, null));
    expect(listening.failed, isFalse);
    expect(player.tracks, hasLength(3));
  });

  test('a second request while preparing is dropped', () async {
    // Arrange
    final gate = Completer<Map<int, String>>();
    when(() => source.files(any())).thenAnswer((_) => gate.future);

    // Act
    final first = listening.recite(112);
    final preparing = listening.preparing;
    await listening.recite(1);
    gate.complete(files);
    await first;

    // Assert
    expect(preparing, isTrue);
    expect(player.start, 1);
    verify(() => source.files(any())).called(1);
  });

  test('the verse being recited follows the position', () async {
    // Arrange
    final seen = <int?>[];
    listening.addListener(() => seen.add(listening.verse));

    // Act
    await player.report('7/112', at: 0);
    await player.report('7/112', at: 1);
    await player.report('7/112', at: 2);
    await player.report('7/112', at: 9);

    // Assert
    expect(listening.surah, 112);
    // Once when it starts, once with the times, then only on another verse.
    expect(seen, [null, 1, 2, null]);
  });

  test('the times of the surah before never mark the next one', () async {
    // Arrange
    await player.report('7/112', at: 0);
    final gate = Completer<List<VerseTime>>();
    when(() => source.verseTimes(any(), 114)).thenAnswer((_) => gate.future);

    // Act
    await player.report('7/114', at: 0);
    final waiting = listening.verse;
    gate.complete(times);
    await pumpEventQueue();

    // Assert
    expect(waiting, isNull);
    expect((listening.surah, listening.verse), (114, 1));
  });

  test('late times of a surah already left are dropped', () async {
    // Arrange
    final gate = Completer<List<VerseTime>>();
    when(() => source.verseTimes(any(), 112)).thenAnswer((_) => gate.future);
    await player.report('7/112', at: 0);

    // Act
    await player.report('m1/1', at: 0);
    gate.complete(times);
    await pumpEventQueue();

    // Assert
    expect((listening.surah, listening.verse), (1, null));
  });

  test('without the times the recitation goes on unmarked', () async {
    // Arrange
    when(() => source.verseTimes(any(), any())).thenThrow(Exception('offline'));

    // Act
    await player.report('7/112', at: 0);

    // Assert
    expect(listening.now!.playing, isTrue);
    expect((listening.verse, listening.failed), (null, false));
  });

  test('a broken stream is reported and playing again clears it', () async {
    // Act
    await player.report('7/112', at: 0, playing: false, failed: true);
    final broken = listening.failed;
    await player.report('7/112', at: 0);

    // Assert
    expect((broken, listening.failed), (true, false));
  });

  test('the radio is one endless track without a surah', () async {
    // Act
    await listening.tuneTo((name: 'إذاعة', url: 'https://radio.example/a/1'));
    await player.report('https://radio.example/a/1', at: 0);

    // Assert
    expect(player.tracks, [
      (
        id: 'https://radio.example/a/1',
        url: 'https://radio.example/a/1',
        title: 'إذاعة',
        artist: 'راديو القرآن',
      ),
    ]);
    expect((listening.surah, listening.verse), (null, null));
    verifyNever(() => source.verseTimes(any(), any()));
  });

  test(
    'a new reciter takes over at the same verse and is remembered',
    () async {
      // Arrange
      await player.report('7/112', at: 2);

      // Act
      await listening.choose(quranComReciters[1]);

      // Assert
      expect(player.tracks![player.start!].id, '6/112');
      expect(player.from, const Duration(seconds: 2));
      expect(
        Listening(diary, source, player).reciter.name,
        'محمود خليل الحصري',
      );
    },
  );

  test('a new reciter without this surah only gets chosen', () async {
    // Arrange
    await player.report('7/112', at: 2);

    // Act
    await listening.choose(partial);

    // Assert
    expect(listening.reciter.id, 'm1');
    expect(player.tracks, isNull);
  });

  test('choosing a reciter in silence plays nothing', () async {
    // Act
    await listening.choose(partial);

    // Assert
    expect(listening.reciter.name, 'أحمد');
    expect(player.tracks, isNull);
  });

  test('a saved reciter that cannot be read falls back to the first', () {
    // Arrange
    final broken = ['', 'null', '{"id":3}'];

    // Act
    final names = [
      for (final value in broken)
        (() {
          diary.put('set.reciter', value);
          return listening.reciter.name;
        })(),
    ];

    // Assert
    expect(names, List.filled(3, afasy.name));
  });

  test('the controls reach the player', () async {
    // Act
    await player.report('7/112', at: 0);
    await listening.toggle();
    await player.report('7/112', at: 0, playing: false);
    await listening.toggle();
    await listening.next();
    await listening.previous();
    await listening.stop();

    // Assert
    expect(player.asked, ['pause', 'resume', 'next', 'previous', 'stop']);
  });

  test('stopping clears a failure', () async {
    // Arrange
    await listening.recite(50);

    // Act
    await listening.stop();
    await player.silence();

    // Assert
    expect((listening.failed, listening.now), (false, null));
  });

  test('closing the app stops listening to the player', () {
    // Arrange
    final other = FakePlayer();
    final closed = Listening(diary, source, other);
    expect(other.isHeard, isTrue);

    // Act
    closed.dispose();

    // Assert
    expect(other.isHeard, isFalse);
  });
}
