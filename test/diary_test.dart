import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/adhkar.dart';
import 'package:zikray/diary.dart';
import 'package:zikray/prayers.dart';

import 'helpers.dart';

void main() {
  late Directory dir;
  late File file;

  setUpAll(setUpZones);
  setUp(() {
    dir = Directory.systemTemp.createTempSync('zikray_test');
    file = File('${dir.path}/deep/diary.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('what is written survives a restart', () {
    // Arrange
    Diary(file).put('quran.2026-12-23', '4');

    // Act
    final reopened = Diary(file);

    // Assert
    expect(reopened.pages('2026-12-23'), 4);
  });

  test('two open copies of the diary do not lose each other writes', () {
    // Arrange
    final app = Diary(file);
    final robot = Diary(file);

    // Act
    app.put('kahf.a', '1');
    robot.put('kahf.b', '1');
    app.reload();

    // Assert
    expect(app.kahfDone('a'), isTrue);
    expect(app.kahfDone('b'), isTrue);
    expect(Diary(file).kahfDone('a'), isTrue);
  });

  test('a damaged file is kept aside and the diary starts empty', () {
    // Arrange
    file
      ..createSync(recursive: true)
      ..writeAsStringSync('{"kahf.a": [');

    // Act
    final diary = Diary(file);

    // Assert
    expect(diary.kahfDone('a'), isFalse);
    expect(File('${file.path}.bad').readAsStringSync(), '{"kahf.a": [');
  });

  test('the newest write wins whichever way the merge goes', () {
    // Arrange
    final old = Diary(null, clock: () => 100)..put('kahf.a', 'old');
    final fresh = Diary(null, clock: () => 200)..put('kahf.a', 'fresh');

    // Act
    final changedOld = old.importShared(fresh.exportShared());
    final changedFresh = fresh.importShared(old.exportShared());

    // Assert
    expect(old['kahf.a'], 'fresh');
    expect(fresh['kahf.a'], 'fresh');
    expect(changedOld, isTrue);
    expect(changedFresh, isFalse);
  });

  test('a device with a slow clock can still change what it sees', () {
    // Arrange
    final fast = Diary(null, clock: () => 900)..put('kahf.a', '1');
    final slow = Diary(null, clock: () => 100)
      ..importShared(fast.exportShared());

    // Act
    slow.put('kahf.a', '0');
    fast.importShared(slow.exportShared());

    // Assert
    expect(fast['kahf.a'], '0');
  });

  test('settings neither leave the device nor arrive from another', () {
    // Arrange
    final here = Diary(null, clock: () => 1)..put('set.sound', '0');
    final there = Diary(null, clock: () => 2)..put('set.sound', '1');

    // Act
    here.importShared('{"set.sound": ["1", 999]}');

    // Assert
    expect(here.sound, isFalse);
    expect(there.exportShared(), isNot(contains('set.')));
  });

  test('malformed sync data is refused', () {
    // Arrange
    final diary = memoryDiary();

    // Act
    bool wrongShape() => diary.importShared('[1]');
    bool wrongEntry() => diary.importShared('{"kahf.a": "1"}');

    // Assert
    expect(wrongShape, throwsFormatException);
    expect(wrongEntry, throwsFormatException);
    expect(diary.kahfDone('a'), isFalse);
  });

  test('prayed in time and prayed late are told apart and can be undone', () {
    // Arrange
    final diary = memoryDiary();
    final asr = slotOf(Prayer.asr);

    // Act
    diary.setPrayed(asr, asr.at);
    final inTime = diary.mark(asr);
    diary.setPrayed(asr, asr.end);
    final late = diary.mark(asr);
    diary.clearPrayed(asr);

    // Assert
    expect(inTime, Mark.onTime);
    expect(late, Mark.late);
    expect(diary.mark(asr), Mark.none);
  });

  test('only started prayers since installation are counted', () {
    // Arrange
    final asr = slotOf(Prayer.asr);
    final diary = Diary(null, clock: () => asr.at.millisecondsSinceEpoch);

    // Act
    final dhuhr = diary.counts(slotOf(Prayer.dhuhr), cairo(23, 0));
    final current = diary.counts(asr, asr.at);
    final future = diary.counts(slotOf(Prayer.maghrib), asr.at);

    // Assert
    expect(dhuhr, isFalse);
    expect(current, isTrue);
    expect(future, isFalse);
  });

  test('pages never go below zero', () {
    // Arrange
    final diary = memoryDiary();

    // Act
    diary.setPages('d', -1);

    // Assert
    expect(diary.pages('d'), 0);
  });

  test('defaults apply until a setting is chosen', () {
    // Arrange
    final diary = memoryDiary();
    final before = (diary.city.name, diary.preMinutes, diary.zikrMinutes);

    // Act
    diary
      ..put('set.city', 'أسوان')
      ..put('set.pre', '5')
      ..put('set.zikr', 'garbage');

    // Assert
    expect(before, ('القاهرة', 10, 20));
    expect(diary.targetPages, 2);
    expect(diary.sound, isTrue);
    expect(diary.stats, isTrue);
    expect(diary.city.name, 'أسوان');
    expect(diary.preMinutes, 5);
    expect(diary.zikrMinutes, 20);
  });

  test('finishing one period leaves the other open', () {
    // Arrange
    final diary = memoryDiary();

    // Act
    diary.setAdhkarDone('d', Period.morning);

    // Assert
    expect(diary.adhkarDone('d', Period.morning), isTrue);
    expect(diary.adhkarDone('d', Period.evening), isFalse);
  });

  test(
    'settings sent by another device are dropped, the rest is announced',
    () {
      // Arrange
      final diary = memoryDiary();
      var told = 0;
      diary.addListener(() => told++);
      const sent = '{"set.city":["أسوان",5],"kahf.2026-12-25":["1",5]}';

      // Act
      final first = diary.importShared(sent);
      final toldFirst = told;
      final again = diary.importShared(sent);

      // Assert
      expect(first, isTrue);
      expect(again, isFalse);
      expect(toldFirst, 1);
      expect(told, 1);
      expect(diary['set.city'], isNull);
      expect(diary.kahfDone('2026-12-25'), isTrue);
    },
  );

  test('a sunnah is ticked for its own day and can be taken back', () {
    // Arrange
    final diary = memoryDiary();
    final isha = slotOf(Prayer.isha);
    final tomorrow = slotOf(Prayer.isha, day: 24);

    // Act
    diary.setSunnah(isha, Sunnah.witr, done: true);
    final ticked = [
      diary.sunnahDone(isha, Sunnah.witr),
      diary.sunnahDone(isha, Sunnah.shaf),
      diary.sunnahDone(tomorrow, Sunnah.witr),
      diary.mark(isha) != Mark.none,
    ];
    diary.setSunnah(isha, Sunnah.witr, done: false);

    // Assert
    expect(ticked, [true, false, false, false]);
    expect(diary.sunnahDone(isha, Sunnah.witr), isFalse);
  });

  test('al-Kahf is ticked for its own Friday only', () {
    // Arrange
    final diary = memoryDiary();

    // Act
    diary.setKahfDone('2026-12-25');

    // Assert
    expect(diary.kahfDone('2026-12-25'), isTrue);
    expect(diary.kahfDone('2027-01-01'), isFalse);
  });

  test(
    'the khatma and tasbih reach the other device, the Hijri day does not',
    () {
      // Arrange
      final phone = memoryDiary();
      final pc = memoryDiary();

      // Act
      phone
        ..setMushafPage(77)
        ..addKhatma()
        ..addKhatma()
        ..setTasbih('2026-12-24', 33)
        ..put('set.hijri', '-1');
      pc.importShared(phone.exportShared());

      // Assert
      expect(pc.mushafPage, 77);
      expect(pc.khatmas, 2);
      expect(pc.tasbih('2026-12-24'), 33);
      expect(pc.tasbih('2026-12-25'), 0);
      expect((phone.hijriShift, pc.hijriShift), (-1, 0));
    },
  );

  test('a bookmark outside the mushaf is brought back inside', () {
    // Arrange
    final diary = memoryDiary();

    // Act
    final pages = [
      for (final p in [0, 1, 604, 605]) (diary..setMushafPage(p)).mushafPage,
    ];

    // Assert
    expect(pages, [1, 1, 604, 604]);
  });

  test('the first account takes over what was written without one', () {
    // Arrange
    final diary = Diary(file)..put('quran.2026-12-23', '4');

    // Act
    diary.switchTo('ali');

    // Assert
    expect(diary.pages('2026-12-23'), 4);
    expect(Diary(file).pages('2026-12-23'), 4);
  });

  test('each account finds its own diary and settings', () {
    // Arrange
    final diary = Diary(file)
      ..put('set.welcomed', '1')
      ..switchTo('ali')
      ..put('set.city', 'أسوان')
      ..put('set.pre', '5')
      ..put('quran.2026-12-23', '4');

    // Act
    diary.switchTo('mona');
    final mona = (
      diary.city.name,
      diary.preMinutes,
      diary.pages('2026-12-23'),
      diary['set.welcomed'],
    );
    diary
      ..put('quran.2026-12-23', '9')
      ..switchTo('ali');

    // Assert
    expect(mona, ('القاهرة', 10, 0, '1'));
    expect(diary.city.name, 'أسوان');
    expect(diary.preMinutes, 5);
    expect(diary.pages('2026-12-23'), 4);
    expect((diary..switchTo('mona')).pages('2026-12-23'), 9);
  });

  test('signing in again to the same account changes nothing', () {
    // Arrange
    final diary = Diary(file)
      ..switchTo('ali')
      ..put('quran.2026-12-23', '4');
    var told = 0;
    diary.addListener(() => told++);

    // Act
    diary.switchTo('ali');

    // Assert
    expect(diary.pages('2026-12-23'), 4);
    expect(told, 0);
  });

  test('another part of the app follows the change of account', () {
    // Arrange
    final app = Diary(file)
      ..switchTo('ali')
      ..put('quran.2026-12-23', '4');
    final reader = Diary(file);
    final writer = Diary(file);
    var told = 0;
    reader.addListener(() => told++);

    // Act
    app.switchTo('mona');
    reader.reload();
    writer.put('kahf.2026-12-25', '1');
    app.reload();

    // Assert
    expect(reader.pages('2026-12-23'), 0);
    expect(told, 1);
    expect(app.pages('2026-12-23'), 0);
    expect(app.kahfDone('2026-12-25'), isTrue);
    app.switchTo('ali');
    expect(app.pages('2026-12-23'), 4);
    expect(app.kahfDone('2026-12-25'), isFalse);
  });

  test('only news from another part of the app is told', () {
    // Arrange
    final app = Diary(file)..switchTo('ali');
    final reader = Diary(file);
    var told = 0;
    reader.addListener(() => told++);

    // Act
    reader.reload();
    final quiet = told;
    app.put('quran.2026-12-23', '4');
    reader.reload();

    // Assert
    expect((quiet, told), (0, 1));
    expect(reader.pages('2026-12-23'), 4);
  });

  test('a diary whose file is gone keeps what it has in memory', () {
    // Arrange
    final diary = Diary(file)
      ..switchTo('ali')
      ..put('quran.2026-12-23', '4');
    file.deleteSync();

    // Act
    diary.reload();
    diary.put('quran.2026-12-24', '2');

    // Assert
    final reopened = Diary(file);
    expect(reopened.pages('2026-12-23'), 4);
    expect(reopened.pages('2026-12-24'), 2);
  });

  test('signing in is seen by the others even when the clock went back', () {
    // Arrange
    var now = 1000;
    final app = Diary(file, clock: () => now)
      ..switchTo('ali')
      ..put('quran.2026-12-23', '4')
      ..leaveAccount();
    final reader = Diary(file, clock: () => now);

    // Act
    now = 10;
    app
      ..switchTo('mona')
      ..switchTo('ali');
    reader.reload();

    // Assert
    expect(reader['set.account'], 'ali');
  });

  test('after leaving an account the next one takes the diary over', () {
    // Arrange
    final diary = Diary(file)
      ..switchTo('ali')
      ..put('quran.2026-12-23', '4')
      ..leaveAccount();

    // Act
    diary.switchTo('mona');

    // Assert
    expect(diary.pages('2026-12-23'), 4);
  });

  test('only a call keeps the adhan quiet, unless the user wants silence', () {
    // Arrange
    final asIs = memoryDiary();
    final silent = memoryDiary()..put('set.adhanSilent', '0');
    List<bool> plays(Diary d) => [
      d.playsAdhan(isBusy: false, inCall: false),
      d.playsAdhan(isBusy: true, inCall: false),
      d.playsAdhan(isBusy: true, inCall: true),
    ];

    // Act
    final (heard, hushed) = (plays(asIs), plays(silent));

    // Assert
    expect(heard, [true, true, false]);
    expect(hushed, [true, false, false]);
  });

  test('there is no adhan where the adhan or all sound is off', () {
    // Arrange
    final noAdhan = memoryDiary()..put('set.adhan', '0');
    final noSound = memoryDiary()..put('set.sound', '0');

    // Act
    final plays = [
      for (final d in [noAdhan, noSound])
        d.playsAdhan(isBusy: false, inCall: false),
    ];

    // Assert
    expect(plays, [false, false]);
  });

  test('settings travel only when asked, and the phone\'s own never do', () {
    // Arrange
    final sender = memoryDiary()
      ..put('set.city', 'أسوان')
      ..put('set.stats', '0')
      ..put('quran.2026-12-23', '4');
    final (plain, full) = (memoryDiary(), memoryDiary());
    const forged = '{"set.last":["call.x",99],"set.account":["x",99]}';

    // Act
    plain.importShared(sender.exportShared(settings: true));
    full.importShared(sender.exportShared(settings: true), settings: true);
    final changed = full.importShared(forged, settings: true);

    // Assert
    expect((plain.city.name, plain.pages('2026-12-23')), ('القاهرة', 4));
    expect((full.city.name, full.pages('2026-12-23')), ('أسوان', 4));
    expect((full.stats, full['set.last'], changed), (true, null, false));
  });

  test('the adhan and fasting are on, and the night prayer off, at first', () {
    // Arrange
    final diary = memoryDiary();

    // Act
    final first = (diary.adhan, diary.fasting, diary.qiyam);
    diary
      ..put('set.adhan', '0')
      ..put('set.fast', '0')
      ..put('set.qiyam', '1');

    // Assert
    expect(first, (true, true, false));
    expect((diary.adhan, diary.fasting, diary.qiyam), (false, false, true));
  });
}
