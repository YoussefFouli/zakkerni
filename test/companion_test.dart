import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/adhkar.dart';
import 'package:zikray/companion.dart';
import 'package:zikray/diary.dart';
import 'package:zikray/prayers.dart';

import 'helpers.dart';

void main() {
  setUpAll(setUpZones);

  late Diary diary;
  late Companion companion;
  setUp(() {
    diary = memoryDiary();
    companion = Companion(diary, realAdhkar());
  });

  Moment after(Slot s, int minutes) =>
      companion.momentAt(s.at.add(Duration(minutes: minutes)));
  void pray(Prayer p, {int day = 23}) {
    final s = slotOf(p, day: day);
    diary.setPrayed(s, s.at);
  }

  test('ten minutes before a prayer the robot asks to get ready', () {
    // Arrange
    pray(Prayer.dhuhr);
    final asr = slotOf(Prayer.asr);

    // Act
    final early = after(asr, -11);
    final m = after(asr, -10);

    // Assert
    expect(early.key, 'idle');
    expect(m.key, 'pre.2026-12-23.asr');
    expect(m.mood, Mood.waiting);
    expect(m.title, 'صلاة العصر قربت');
    expect(m.text, 'جهّز نفسك واتوضى');
    expect(m.ask, Ask.none);
    expect(m.speech, isNull);
  });

  test('before the next prayer an unprayed one can still be ticked', () {
    // Arrange
    final asr = slotOf(Prayer.asr);

    // Act
    final m = after(asr, -5);

    // Assert
    expect(m.text, 'لسه معاك وقت تصلي الظهر');
    expect(m.ask, Ask.prayed);
    expect(m.slot!.prayer, Prayer.dhuhr);
  });

  test('at the prayer time the robot calls by name', () {
    // Arrange
    final maghrib = slotOf(Prayer.maghrib);

    // Act
    final m = after(maghrib, 0);

    // Assert
    expect(m.key, 'call.2026-12-23.maghrib.0');
    expect(m.mood, Mood.calling);
    expect(m.text, 'حيّ على الصلاة');
    expect(m.speech, 'حان الآن موعد صلاة المغرب');
    expect(m.slot!.prayer, Prayer.maghrib);
    expect(m.ask, Ask.prayed);
  });

  test('it reminds every fifteen minutes and gives up after six', () {
    // Arrange
    final dhuhr = slotOf(Prayer.dhuhr);

    // Act
    final keys = [
      for (final t in [14, 15, 94]) after(dhuhr, t).key,
    ];
    final quiet = after(dhuhr, 110);

    // Assert
    expect(keys.map((k) => k.split('.').last), ['0', '1', '6']);
    expect(after(dhuhr, 15).speech, 'لا تنسَ صلاة الظهر');
    expect(after(dhuhr, 15).title, 'فاكر صلاة الظهر؟');
    expect(after(dhuhr, 15).text, 'لسه الوقت معاك، قوم صلّي');
    expect(quiet.key, 'idle');
    expect(quiet.ask, Ask.prayed);
    expect(quiet.slot!.prayer, Prayer.dhuhr);
  });

  test('adhkar still come between the reminders of an unprayed prayer', () {
    // Arrange
    final asr = slotOf(Prayer.asr);

    // Act
    final shown = {
      for (final t in [19, 20, 25, 27, 28, 30, 45]) t: after(asr, t),
    };

    // Assert
    expect(shown[19]!.key, 'call.2026-12-23.asr.1');
    expect(shown[20]!.key, 'idle');
    expect(shown[20]!.ask, Ask.prayed);
    expect(shown[25]!.key, 'zikr.2026-12-23.asr.1');
    expect(shown[25]!.title, 'أذكار المساء');
    expect(shown[27]!.key, shown[25]!.key);
    expect(shown[28]!.key, 'idle');
    expect(shown[30]!.key, 'call.2026-12-23.asr.2');
    expect(shown[45]!.key, 'call.2026-12-23.asr.3');
  });

  test('every interval gets adhkar in while a prayer is unprayed', () {
    for (final every in [10, 20, 30, 60]) {
      // Arrange
      diary.put('set.zikr', '$every');
      final asr = slotOf(Prayer.asr);

      // Act
      final keys = {for (var t = 0; t < 105; t++) after(asr, t).key};

      // Assert
      expect(keys.where((k) => k.startsWith('zikr')), isNotEmpty);
      expect(keys.where((k) => k.startsWith('call')), hasLength(7));
    }
  });

  test('from dhuhr to asr the adhkar are ones for any time of day', () {
    // Arrange
    pray(Prayer.dhuhr);
    final dhuhr = slotOf(Prayer.dhuhr);
    final anytime = realAdhkar()[Period.anytime]!.map((z) => z.text);

    // Act
    final shown = [
      for (final t in [20, 40, 60, 80]) after(dhuhr, t),
    ];

    // Assert
    expect(shown.map((m) => m.title).toSet(), {'وقت الذكر'});
    expect(shown.map((m) => m.text).toSet(), hasLength(4));
    expect(anytime, containsAll(shown.map((m) => m.text)));
    expect(shown.first.speech, shown.first.text);
  });

  test(
    'a zikr is heard from its recording only when the words are the same',
    () {
      // Arrange
      final morning = {
        for (final z in realAdhkar()[Period.morning]!) z.id: z.text,
      };
      final recorded = {
        for (final f in Directory('android/app/src/main/res/raw').listSync())
          ?int.tryParse(f.path.split('zikr_').last.split('.').first),
      };
      final shown = <Moment>[
        for (var d = 1; d <= 28; d++)
          for (final p in Prayer.values)
            for (final t in [20, 40, 60, 80])
              () {
                pray(p, day: d);
                return after(slotOf(p, day: d), t);
              }(),
      ].where((m) => m.key.startsWith('zikr.')).toList();

      // Act
      final (heard, read) = (
        shown.where((m) => m.recording != null),
        shown.where((m) => m.recording == null),
      );

      // Assert
      expect(recorded, containsAll({for (final m in heard) m.recording}));
      for (final m in heard) {
        expect(m.text, morning[m.recording] ?? m.text);
      }
      expect(heard.map((m) => m.title).toSet(), {
        'أذكار الصباح',
        'أذكار المساء',
        'أذكار النوم',
        'صلِّ على النبي ﷺ',
        'وقت الذكر',
      });
      expect(read.map((m) => m.title).toSet(), {'أذكار المساء'});
      expect(
        read.map((m) => m.text),
        everyElement(isNot(isIn(morning.values))),
      );
    },
  );

  test('once prayed the reminders stop', () {
    // Arrange
    final dhuhr = slotOf(Prayer.dhuhr);
    pray(Prayer.dhuhr);

    // Act
    final m = after(dhuhr, 15);

    // Assert
    expect(m.key, 'idle');
    expect(m.alerts, isFalse);
    expect(m.slot, isNull);
    expect(m.title, 'الصلاة الجاية العصر');
  });

  test('fajr is not called after sunrise', () {
    // Arrange
    final sunrise = slotOf(Prayer.fajr).end;

    // Act
    final before = companion.momentAt(
      sunrise.subtract(const Duration(minutes: 1)),
    );
    final at = companion.momentAt(sunrise);

    // Assert
    expect(before.mood, Mood.calling);
    expect(at.mood, isNot(Mood.calling));
    expect(at.ask, isNot(Ask.prayed));
  });

  test('morning adhkar come every twenty minutes and stay three', () {
    // Arrange
    pray(Prayer.fajr);
    final fajr = slotOf(Prayer.fajr);

    // Act
    final shown = {
      for (final t in [1, 19, 20, 22, 23, 40]) t: after(fajr, t),
    };

    // Assert
    expect(shown[1]!.key, 'idle');
    expect(shown[19]!.key, 'idle');
    expect(shown[20]!.key, 'zikr.2026-12-23.fajr.1');
    expect(shown[20]!.title, 'أذكار الصباح');
    expect(shown[22]!.key, shown[20]!.key);
    expect(shown[23]!.key, 'idle');
    expect(shown[40]!.text, isNot(shown[20]!.text));
  });

  test('evening adhkar follow asr and maghrib with evening wording', () {
    // Arrange
    pray(Prayer.asr);
    pray(Prayer.maghrib);
    final evening = realAdhkar()[Period.evening]!.map((z) => z.text);

    // Act
    final asr = after(slotOf(Prayer.asr), 20);
    final maghrib = after(slotOf(Prayer.maghrib), 20);

    // Assert
    expect(asr.title, 'أذكار المساء');
    expect(maghrib.title, 'أذكار المساء');
    expect(evening, containsAll([asr.text, maghrib.text]));
  });

  test('Quran is shown without a synthetic voice, other adhkar are spoken', () {
    // Arrange
    pray(Prayer.fajr);
    final fajr = slotOf(Prayer.fajr);

    // Act
    final shown = [
      for (var d = 0; d < 30; d++)
        () {
          final s = PrayerClock(cities.first).day(cairo(12, 0, day: 1 + d))[0];
          diary.setPrayed(s, s.at);
          return companion.momentAt(s.at.add(const Duration(minutes: 20)));
        }(),
    ];

    // Assert
    expect(fajr.prayer, Prayer.fajr);
    expect(shown.where((m) => m.text.contains('﴿')), isNotEmpty);
    for (final m in shown) {
      expect(m.speech, m.text.contains('﴿') ? isNull : m.text);
    }
  });

  test('finished morning adhkar make room for general ones', () {
    // Arrange
    pray(Prayer.fajr);
    diary.setAdhkarDone('2026-12-23', Period.morning);
    final anytime = realAdhkar()[Period.anytime]!.map((z) => z.text);

    // Act
    final m = after(slotOf(Prayer.fajr), 20);

    // Assert
    expect(m.title, 'وقت الذكر');
    expect(anytime, contains(m.text));
  });

  test('after isha the bedtime adhkar come until they are done', () {
    // Arrange
    pray(Prayer.isha);
    final isha = slotOf(Prayer.isha);
    final sleep = realAdhkar()[Period.sleep]!.map((z) => z.text);

    // Act
    final m = after(isha, 20);
    final late = after(isha, 200);
    diary.setAdhkarDone('2026-12-23', Period.sleep);
    final done = after(isha, 20);

    // Assert
    expect(m.title, 'أذكار النوم');
    expect(sleep, contains(m.text));
    expect(late.key, 'sleep');
    expect(done.key, 'idle');
  });

  test('Friday night has the bedtime adhkar, not surat al-Kahf', () {
    // Arrange
    pray(Prayer.isha, day: 25);

    // Act
    final m = after(slotOf(Prayer.isha, day: 25), 60 + 20 * 3);

    // Assert
    expect(m.ask, isNot(Ask.kahf));
  });

  test('Friday general adhkar are salawat once the evening ones are done', () {
    // Arrange
    pray(Prayer.asr, day: 25);
    diary.setAdhkarDone('2026-12-25', Period.evening);

    // Act
    final m = after(slotOf(Prayer.asr, day: 25), 20);

    // Assert
    expect(m.title, 'صلِّ على النبي ﷺ');
  });

  test('the evening before a recommended fast says so, once', () {
    // Arrange
    pray(Prayer.isha);
    diary.put('set.zikr', '0');
    final isha = slotOf(Prayer.isha);

    // Act
    final shown = {
      for (final t in [44, 45, 47, 48]) t: after(isha, t),
    };
    diary.put('set.fast', '0');
    final off = after(isha, 45);

    // Assert
    expect(shown[44]!.key, 'idle');
    expect(shown[45]!.key, 'fast.2026-12-23');
    expect(shown[45]!.text, 'بكرة من الأيام البيض، لو ناوي تصوم جهّز سحورك');
    expect(shown[45]!.speech, 'غدا من الأيام البيض، وصيامه سنة');
    expect(shown[45]!.alerts, isTrue);
    expect(shown[47]!.key, shown[45]!.key);
    expect(shown[48]!.key, 'idle');
    expect(off.key, 'idle');
  });

  test('no fast is announced before an ordinary day', () {
    // Arrange
    pray(Prayer.isha, day: 24);
    diary.put('set.zikr', '0');

    // Act
    final m = after(slotOf(Prayer.isha, day: 24), 45);

    // Assert
    expect(m.key, 'idle');
  });

  test('the last third of the night is announced only when asked for', () {
    // Arrange
    pray(Prayer.isha);
    final sunset = slotOf(Prayer.maghrib).at;
    final fajr = slotOf(Prayer.fajr, day: 24).at;
    final third = fajr.subtract(fajr.difference(sunset) ~/ 3);
    Moment at(int minutes) =>
        companion.momentAt(third.add(Duration(minutes: minutes, seconds: 1)));

    // Act
    final off = at(0);
    diary.put('set.qiyam', '1');
    final (before, on, last) = (at(-2), at(0), at(4));
    final (after, later) = (at(5), at(20));

    // Assert
    expect(off.key, 'sleep');
    expect(before.key, 'sleep');
    expect(on.key, 'qiyam.2026-12-23');
    expect(on.speech, 'حان الآن الثلث الأخير من الليل');
    expect(last.key, on.key);
    expect(after.key, 'sleep');
    expect(later.key, isNot(on.key));
  });

  test('the night prayer is not called for in the daytime', () {
    // Arrange
    diary
      ..put('set.qiyam', '1')
      ..put('set.zikr', '0');
    pray(Prayer.dhuhr);

    // Act
    final keys = {
      for (var t = 20; t < 150; t++) after(slotOf(Prayer.dhuhr), t).key,
    };

    // Assert
    expect(keys.where((k) => k.startsWith('qiyam')), isEmpty);
  });

  test('only the first call of a prayer is its adhan', () {
    // Arrange
    final asr = slotOf(Prayer.asr);

    // Act
    final moments = [
      companion.momentAt(asr.at.subtract(const Duration(minutes: 5))),
      after(asr, 0),
      after(asr, 15),
    ];

    // Assert
    expect(moments.map((m) => m.isAdhan), [false, true, false]);
  });

  test('zero minutes turns the periodic adhkar off', () {
    // Arrange
    pray(Prayer.fajr);
    diary.put('set.zikr', '0');

    // Act
    final m = after(slotOf(Prayer.fajr), 20);

    // Assert
    expect(m.key, 'idle');
  });

  test('Friday noon alternates salawat and surat al-Kahf until it is read', () {
    // Arrange
    pray(Prayer.dhuhr, day: 25);
    final dhuhr = slotOf(Prayer.dhuhr, day: 25);

    // Act
    final salawat = after(dhuhr, 20);
    final kahf = after(dhuhr, 60);
    diary.setKahfDone('2026-12-25');
    final afterwards = after(dhuhr, 60);

    // Assert
    expect(salawat.title, 'صلِّ على النبي ﷺ');
    expect(salawat.speech, contains('مُحَمَّد'));
    expect(kahf.ask, Ask.kahf);
    expect(kahf.text, 'ما تنساش سورة الكهف');
    expect(afterwards.title, 'صلِّ على النبي ﷺ');
  });

  test('after isha the wird is mentioned until the pages are read', () {
    // Arrange
    pray(Prayer.isha);
    final isha = slotOf(Prayer.isha);
    diary
      ..setPages('2026-12-23', 1)
      ..put('set.zikr', '0');

    // Act
    final moments = {
      for (final t in [30, 59, 60, 63, 75, 90]) t: after(isha, t),
    };
    diary.setPages('2026-12-23', 2);
    final done = after(isha, 60);
    diary.setPages('2026-12-23', 3);
    final beyond = after(isha, 60);

    // Assert
    expect(moments[30]!.key, 'idle');
    expect(moments[59]!.key, 'idle');
    expect(moments[60]!.key, 'wird.2026-12-23.2');
    expect(moments[60]!.text, 'قريت 1 من 2 صفحات');
    expect(moments[60]!.ask, Ask.pages);
    expect(moments[63]!.key, 'idle');
    expect(moments[90]!.key, 'wird.2026-12-23.3');
    expect(moments[75]!.key, 'idle');
    expect(done.key, 'idle');
    expect(beyond.key, 'idle');
  });

  test('in Ramadan the robot asks for tarawih until it is prayed', () {
    // Arrange
    final isha = ishaIn2027(2, 8);
    diary.setPrayed(isha, isha.at);

    // Act
    final keys = [
      for (final t in [29, 30, 32, 33]) after(isha, t).key,
    ];
    final m = after(isha, 30);
    diary.setSunnah(isha, Sunnah.tarawih, done: true);
    final prayed = after(isha, 30);

    // Assert
    expect(keys, ['idle', 'tarawih.2027-02-08', 'tarawih.2027-02-08', 'idle']);
    expect((m.mood, m.ask, m.slot), (Mood.dhikr, Ask.tarawih, null));
    expect(m.title, 'صلاة التراويح');
    expect(m.text, 'رمضان كريم، ما تفوتش التراويح');
    expect(m.speech, 'رمضان كريم، لا تنسَ صلاة التراويح');
    expect(prayed.key, 'idle');
  });

  test('nobody is asked for tarawih outside Ramadan', () {
    // Arrange
    final [ordinary, eid] = [slotOf(Prayer.isha), ishaIn2027(3, 8)];
    for (final s in [ordinary, eid]) {
      diary.setPrayed(s, s.at);
    }

    // Act
    final keys = [after(ordinary, 30).key, after(eid, 30).key];

    // Assert
    expect(keys, ['idle', 'idle']);
  });

  test('the robot asks for shaf and witr until both are prayed', () {
    // Arrange
    pray(Prayer.isha);
    final isha = slotOf(Prayer.isha);

    // Act
    final keys = [
      for (final t in [104, 105, 107, 108]) after(isha, t).key,
    ];
    final m = after(isha, 105);
    diary.setSunnah(isha, Sunnah.shaf, done: true);
    final half = after(isha, 105);
    diary.setSunnah(isha, Sunnah.witr, done: true);
    final both = after(isha, 105);

    // Assert
    expect(keys, ['idle', 'witr.2026-12-23', 'witr.2026-12-23', 'idle']);
    expect((m.mood, m.ask, m.slot), (Mood.dhikr, Ask.witr, null));
    expect(m.title, 'الشفع والوتر');
    expect(m.text, 'اختم صلاتك بيهم قبل ما تنام');
    expect(m.speech, 'لا تنسَ الشفع والوتر');
    expect(half.key, 'witr.2026-12-23');
    expect(both.key, 'idle');
  });

  test('tarawih and witr get their turn also while isha is unprayed', () {
    // Arrange
    final isha = ishaIn2027(2, 8);

    // Act
    final keys = {for (var t = 0; t < 180; t++) after(isha, t).key};

    // Assert
    expect(keys, containsAll(['tarawih.2027-02-08', 'witr.2027-02-08']));
  });

  test('the robot sleeps three hours after isha, and only then', () {
    // Arrange
    pray(Prayer.isha);
    pray(Prayer.fajr);
    diary.put('set.zikr', '0');
    final isha = slotOf(Prayer.isha);

    // Act
    final awake = [after(isha, 179), after(slotOf(Prayer.fajr), 240)];
    final asleep = [after(isha, 180), after(isha, 300)];

    // Assert
    expect(awake.map((m) => (m.key, m.mood)).toSet(), {('idle', Mood.idle)});
    expect(asleep.map((m) => (m.key, m.mood)).toSet(), {
      ('sleep', Mood.sleeping),
    });
  });

  test('an alert is announced once, also after a restart', () {
    // Arrange
    final m = after(slotOf(Prayer.asr), 0);

    // Act
    final first = companion.announce(m);
    final again = companion.announce(m);
    final restarted = Companion(diary, realAdhkar()).announce(m);
    final idle = companion.announce(const Moment('idle', Mood.idle, ''));

    // Assert
    expect(first, isTrue);
    expect(again, isFalse);
    expect(restarted, isFalse);
    expect(idle, isFalse);
  });

  test('the next alarm is the next different alert, to the minute', () {
    // Arrange
    final dhuhr = slotOf(Prayer.dhuhr);
    final asr = slotOf(Prayer.asr);

    // Act
    final nag = companion.nextAlert(dhuhr.at);
    pray(Prayer.dhuhr);
    final zikr = companion.nextAlert(dhuhr.at);
    diary.put('set.zikr', '0');
    final pre = companion.nextAlert(dhuhr.at);

    // Assert
    expect(nag, dhuhr.at.add(const Duration(minutes: 15)));
    expect(zikr, dhuhr.at.add(const Duration(minutes: 20)));
    expect(pre, asr.at.subtract(const Duration(minutes: 10)));
  });

  test('a new city brings its own times', () {
    // Arrange
    diary.put('set.city', 'مكة المكرمة');

    // Act
    companion.settingsChanged();

    // Assert
    expect(companion.clock.city.name, 'مكة المكرمة');
  });
}
