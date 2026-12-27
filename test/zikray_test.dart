import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zikray/adhkar.dart';
import 'package:zikray/companion.dart';
import 'package:zikray/diary.dart';
import 'package:zikray/platform/windows_system.dart';
import 'package:zikray/prayers.dart';
import 'package:zikray/zikray.dart';

import 'helpers.dart';

void main() {
  setUpAll(setUpZones);

  late Diary diary;
  late MockSpeaker speaker;
  late DateTime now;
  var busy = false;
  setUp(() {
    diary = memoryDiary();
    speaker = quietSpeaker();
    now = slotOf(Prayer.asr).at;
    busy = false;
  });

  Zikray make({bool announces = true}) => Zikray(
    diary,
    realAdhkar(),
    speaker: speaker,
    clock: () => now,
    isBusy: () async => busy,
    announces: announces,
  );

  test('the call to prayer is spoken once and shown', () async {
    // Arrange
    final zikray = make();

    // Act
    await zikray.tick();
    await zikray.tick();

    // Assert
    verify(() => speaker.say('حان الآن موعد صلاة العصر')).called(1);
    expect(zikray.bubbleOpen, isTrue);
    expect(zikray.mood, Mood.calling);
  });

  test(
    'in a meeting it stays silent, then shows the bubble when free',
    () async {
      // Arrange
      final zikray = make();
      busy = true;

      // Act
      await zikray.tick();
      final during = zikray.bubbleOpen;
      busy = false;
      await zikray.tick();

      // Assert
      expect(during, isFalse);
      expect(zikray.bubbleOpen, isTrue);
      verifyNever(() => speaker.say(any()));
    },
  );

  test('ticking an older prayer leaves the current call as it is', () async {
    // Arrange
    final zikray = make();
    await zikray.tick();

    // Act
    zikray.prayed(slotOf(Prayer.fajr));

    // Assert
    expect(diary.mark(slotOf(Prayer.fajr)), Mark.late);
    expect(zikray.bubbleOpen, isTrue);
    expect(zikray.mood, Mood.calling);
    expect(zikray.justPrayed, isNull);
    verifyNever(speaker.stop);
  });

  test('with sound off nothing is spoken', () async {
    // Arrange
    diary.put('set.sound', '0');
    final zikray = make();

    // Act
    await zikray.tick();

    // Assert
    verifyNever(() => speaker.say(any()));
    expect(zikray.bubbleOpen, isTrue);
  });

  test('a screen that does not announce leaves it to the alarm', () async {
    // Arrange
    final zikray = make(announces: false);

    // Act
    await zikray.tick();

    // Assert
    verifyNever(() => speaker.say(any()));
    expect(diary['set.last'], isNull);
  });

  test('ticking a prayer hushes, thanks, then goes back to idle', () async {
    // Arrange
    final zikray = make();
    await zikray.tick();

    // Act
    zikray.prayed(zikray.moment.slot!);
    final thanked = (zikray.mood, zikray.bubbleOpen);
    now = now.add(const Duration(minutes: 1));
    await zikray.tick();

    // Assert
    verify(speaker.stop).called(1);
    expect(diary.mark(slotOf(Prayer.asr)), Mark.onTime);
    expect(thanked, (Mood.happy, true));
    expect(zikray.mood, Mood.idle);
    expect(zikray.bubbleOpen, isFalse);
  });

  test('a hidden bubble returns only with the next reminder', () async {
    // Arrange
    final zikray = make();
    await zikray.tick();

    // Act
    zikray.dismiss();
    await zikray.tick();
    final hidden = zikray.bubbleOpen;
    now = now.add(const Duration(minutes: 15));
    await zikray.tick();

    // Assert
    expect(hidden, isFalse);
    expect(zikray.bubbleOpen, isTrue);
  });

  test('counting every zikr to zero finishes the period', () {
    // Arrange
    final zikray = make();
    final list = zikray.session(Period.evening).$2;

    // Act
    for (final z in list) {
      for (var i = 0; i < z.count; i++) {
        expect(diary.adhkarDone('2026-12-23', Period.evening), isFalse);
        zikray.count(Period.evening, z);
      }
    }
    zikray.count(Period.evening, list.first);

    // Assert
    expect(diary.adhkarDone('2026-12-23', Period.evening), isTrue);
    expect(zikray.remaining(Period.evening, list.first), 0);
    expect(diary.adhkarDone('2026-12-23', Period.morning), isFalse);
  });

  test('pages read after midnight count for the evening before', () {
    // Arrange
    now = cairo(1, 0, day: 24);
    final zikray = make();

    // Act
    zikray.addPages(2);

    // Assert
    expect(diary.pages('2026-12-23'), 2);
    expect(diary.pages('2026-12-24'), 0);
  });

  test(
    'praying witr from the robot ticks the night and closes the bubble',
    () async {
      // Arrange
      final isha = slotOf(Prayer.isha);
      diary.setPrayed(isha, isha.at);
      now = isha.at.add(const Duration(minutes: 105));
      final zikray = make();
      await zikray.tick();
      final asked = zikray.bubbleOpen;

      // Act
      zikray.prayedSunnah([Sunnah.shaf, Sunnah.witr]);

      // Assert
      expect((asked, zikray.bubbleOpen), (true, false));
      expect(diary.sunnahDone(isha, Sunnah.shaf), isTrue);
      expect(diary.sunnahDone(isha, Sunnah.witr), isTrue);
      expect(diary.sunnahDone(isha, Sunnah.tarawih), isFalse);
    },
  );

  test('reading al-Kahf is remembered for the day', () {
    // Arrange
    now = cairo(13, 0, day: 25);
    final zikray = make();

    // Act
    zikray.readKahf();

    // Assert
    expect(diary.kahfDone('2026-12-25'), isTrue);
  });

  test('changing the city moves the clock at once', () {
    // Arrange
    final zikray = make();

    // Act
    diary.put('set.city', 'دبي');

    // Assert
    expect(zikray.now.timeZoneOffset, const Duration(hours: 4));
  });

  test('the week has seven days and ends today', () {
    // Arrange
    final zikray = make();

    // Act
    final days = zikray.week.map((d) => d.first.day).toList();

    // Assert
    expect(days, hasLength(7));
    expect(days.first, '2026-12-17');
    expect(days.last, '2026-12-23');
  });

  test('a microphone with no stop time is in use', () {
    // Arrange
    const idle = '    LastUsedTimeStop    REG_QWORD    0x1dc6f0a11\r\n';
    const live = '$idle    LastUsedTimeStop    REG_QWORD    0x0\r\n';

    // Act
    final results = (micInUse(idle), micInUse(live), micInUse(''));

    // Assert
    expect(results, (false, true, false));
  });

  test('the thanks go away even when a minute was skipped', () async {
    // Arrange
    final zikray = make();
    zikray.prayed(slotOf(Prayer.asr));

    // Act
    now = now.add(const Duration(minutes: 3));
    await zikray.tick();

    // Assert
    expect(zikray.justPrayed, isNull);
    expect(zikray.bubbleOpen, isFalse);
  });

  test('each prayer opens its own adhkar and its own after prayer count', () {
    // Arrange
    final periods = <Prayer, Period>{};
    final keys = <String>{};

    // Act
    for (final p in Prayer.values) {
      now = slotOf(p).at;
      final zikray = make();
      periods[p] = zikray.periodNow;
      keys.add(zikray.session(Period.after).$1);
    }

    // Assert
    expect(periods, {
      Prayer.fajr: Period.morning,
      Prayer.dhuhr: Period.morning,
      Prayer.asr: Period.evening,
      Prayer.maghrib: Period.evening,
      Prayer.isha: Period.sleep,
    });
    expect(keys, hasLength(5));
  });

  test('the khatma end follows the bookmark and the daily pages', () {
    // Arrange
    final zikray = make();
    diary.put('set.pages', '4');

    // Act
    final fresh = zikray.khatmaDays;
    diary.setMushafPage(599);
    zikray.readPage(604);
    zikray.readPage(599);
    final near = zikray.khatmaDays;
    diary.put('set.pages', '0');
    final off = zikray.khatmaDays;

    // Assert
    expect(fresh, 151);
    expect(diary.mushafPage, 600);
    expect(near, 2, reason: 'five pages are left');
    expect(diary.pages(zikray.wirdDay), 2);
    expect(off, isNull);
    expect(diary.khatmas, 0);
  });

  test('changing the Hijri day moves the Ramadan isha at once', () {
    // Arrange
    diary.put('set.city', 'مكة المكرمة');
    final zikray = Zikray(
      diary,
      realAdhkar(),
      speaker: quietSpeaker(),
      clock: () => DateTime.utc(2027, 2, 8, 10),
    );
    addTearDown(zikray.dispose);
    Duration wait() {
      final slots = zikray.companion.clock.day(zikray.now);
      return slots[4].at.difference(slots[3].at);
    }

    // Act
    final before = wait();
    diary.put('set.hijri', '-1');
    final after = wait();

    // Assert
    expect(before, const Duration(hours: 2));
    expect(after, const Duration(minutes: 90));
  });

  test('a khatma plan spreads what is left over the days', () {
    // Arrange
    final diary = memoryDiary();
    final zikray = Zikray(
      diary,
      realAdhkar(),
      speaker: quietSpeaker(),
      clock: () => cairo(12, 0),
    );
    addTearDown(zikray.dispose);

    // Act
    final whole = zikray.pagesToFinishIn(30);
    diary.setMushafPage(605 - 30);
    final last = [zikray.pagesToFinishIn(30), zikray.pagesToFinishIn(7)];

    // Assert
    expect(whole, 21);
    expect(last, [1, 5]);
  });
}
