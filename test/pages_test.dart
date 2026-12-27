import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zikray/adhkar.dart';
import 'package:zikray/diary.dart';
import 'package:zikray/mushaf.dart';
import 'package:zikray/prayers.dart';
import 'package:zikray/zikray.dart';
import 'package:zikray/ui/app.dart';
import 'package:zikray/ui/more_page.dart';
import 'package:zikray/ui/palette.dart';
import 'package:zikray/listening.dart';
import 'package:zikray/reciters.dart';
import 'package:zikray/ui/duas_page.dart';
import 'package:zikray/ui/panel.dart';
import 'package:zikray/ui/qibla_page.dart';
import 'package:zikray/stories.dart';
import 'package:zikray/ui/stories_page.dart';
import 'package:zikray/ui/texts.dart';
import 'package:zikray/ui/today.dart';

import 'helpers.dart';

void main() {
  setUpAll(setUpZones);

  late Diary diary;
  late DateTime now;
  late Zikray zikray;
  late FakePlayer player;
  late MockAudio source;
  late Listening listening;
  var mosques = 0;
  setUpAll(() => registerFallbackValue(quranComReciters.first));
  setUp(() {
    mosques = 0;
    diary = memoryDiary();
    now = slotOf(Prayer.asr).at;
    zikray = Zikray(
      diary,
      realAdhkar(),
      speaker: quietSpeaker(),
      clock: () => now,
    );
    player = FakePlayer();
    source = quranAudio();
    listening = Listening(diary, source, player);
  });
  tearDown(() {
    listening.dispose();
    zikray.dispose();
  });

  Future<void> show(
    WidgetTester t, {
    Compass? compass,
    Size size = const Size(420, 1400),
    double textScale = 1,
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      ZikrayApp(
        home: Panel(
          zikray: zikray,
          compass: compass,
          listening: listening,
          onMosques: () => mosques++,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> open(WidgetTester t, String tab, [More? more]) async {
    await t.tap(find.widgetWithText(NavigationDestination, tab));
    await t.pump();
    if (more != null) {
      final tile = find.text(more.label);
      await t.scrollUntilVisible(
        tile,
        100,
        scrollable: find.descendant(
          of: find.byType(MorePage),
          matching: find.byType(Scrollable),
        ),
      );
      await t.ensureVisible(tile);
      await t.pump();
      await t.tap(tile);
      await t.pump();
    }
  }

  testWidgets('today counts the seconds and shows both dates\' extras', (
    t,
  ) async {
    // Arrange
    final maghrib = slotOf(Prayer.maghrib).at;
    now = maghrib.subtract(const Duration(hours: 1, minutes: 2, seconds: 3));
    await zikray.tick();
    await show(t);

    // Act
    final before = find.text('01:02:03').evaluate().length;
    now = now.add(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));

    // Assert
    expect(before, 1);
    expect(find.text('01:02:02'), findsOneWidget);
    expect(find.text('الصلاة الجاية: المغرب'), findsOneWidget);
    expect(find.text('14 رجب 1448 هـ'), findsOneWidget);
    expect(find.text('الشروق'), findsOneWidget);
    final v = verseOfDay(now);
    final daily = t.widget<Text>(find.text(verse(v.surah, v.verse)));
    expect(daily.style?.fontFamily, scripture.fontFamily);
  });

  testWidgets('a sunnah is ticked and unticked under its prayer', (t) async {
    // Arrange
    final dhuhr = slotOf(Prayer.dhuhr);
    await show(t);
    final chip = find.byTooltip('الظهر، سنة قبلها 4 ركعات');

    // Act
    await t.tap(chip);
    await t.pump();
    final ticked = diary.sunnahDone(dhuhr, Sunnah.beforeDhuhr);
    final shown = t.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'سنة قبلها 4 ركعات'),
    );
    await t.tap(chip);
    await t.pump();

    // Assert
    expect((ticked, shown.selected), (true, true));
    expect(diary.sunnahDone(dhuhr, Sunnah.beforeDhuhr), isFalse);
    expect(diary.mark(dhuhr), Mark.none);
  });

  testWidgets('a sunnah waits for the time of its prayer', (t) async {
    // Arrange
    await show(t);

    // Act
    await t.tap(find.text('الوتر'));
    await t.pump();

    // Assert
    expect(diary.sunnahDone(slotOf(Prayer.isha), Sunnah.witr), isFalse);
    expect(find.text('سنن العشاء، لحد الفجر'), findsNothing);
  });

  testWidgets('witr of last night can be ticked until fajr', (t) async {
    // Arrange
    now = cairo(2, 0, day: 24);
    await zikray.tick();
    await show(t);

    // Act
    // The page is already on the next day, whose isha has not come.
    await t.tap(find.byTooltip('العشاء، الوتر').first);
    await t.pump();

    // Assert
    expect(find.text('سنن العشاء، لحد الفجر'), findsOneWidget);
    expect(diary.sunnahDone(slotOf(Prayer.isha), Sunnah.witr), isTrue);
    expect(
      diary.sunnahDone(slotOf(Prayer.isha, day: 24), Sunnah.witr),
      isFalse,
    );
  });

  testWidgets('tarawih shows by itself when Ramadan comes', (t) async {
    // Arrange
    Future<(int, int)> onPage() async {
      await zikray.tick();
      await show(t);
      return (
        find.text('التراويح').evaluate().length,
        find.text('القاهرة، رمضان كريم').evaluate().length,
      );
    }

    // Act
    final before = await onPage();
    now = ishaIn2027(2, 7).at;
    final eve = await onPage();
    await t.tap(find.text('التراويح'));

    // Assert
    expect((before, eve), ((0, 0), (1, 1)));
    expect(diary.sunnahDone(ishaIn2027(2, 7), Sunnah.tarawih), isTrue);
  });

  testWidgets('the countdown stops at zero', (t) async {
    // Arrange
    await show(t);

    // Act
    now = slotOf(Prayer.maghrib).at.add(const Duration(seconds: 5));
    await t.pump(const Duration(seconds: 1));

    // Assert
    expect(find.byType(Countdown), findsOneWidget);
    expect(find.text('00:00:00'), findsOneWidget);
  });

  testWidgets('reading another surah counts in the wird and keeps the khatma', (
    t,
  ) async {
    // Arrange
    await show(t);
    await open(t, 'القرآن');

    // Act
    await t.enterText(find.byType(TextField), 'البقره');
    await t.pump();
    await t.tap(find.text('مدنية، آياتها 286'));
    await t.pump();
    final header = find.text('سورة البقرة').evaluate().length;
    final mushaf = t.widget<Text>(
      find.textContaining(verseWithNumber(2, 5).$1),
    );
    await t.tap(find.text('قريت الصفحة'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));

    // Assert
    expect(header, 1);
    expect(mushaf.style?.fontFamily, scripture.fontFamily);
    expect(find.text('جزء 1، صفحة 3'), findsOneWidget);
    expect(diary.pages('2026-12-23'), 1);
    expect(diary.mushafPage, 1);
  });

  testWidgets('the khatma moves with its own pages and with the bookmark', (
    t,
  ) async {
    // Arrange
    await show(t);
    await open(t, 'القرآن');
    await t.tap(find.text('ابدأ القراءة'));
    await t.pump();

    // Act
    await t.tap(find.text('قريت الصفحة'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final afterReading = diary.mushafPage;
    await t.fling(find.byType(PageView), const Offset(400, 0), 1500);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byTooltip('كمّل الختمة من هنا'));
    await t.pump();

    // Assert
    expect(afterReading, 2);
    expect(diary.mushafPage, 3);
    expect(find.byTooltip('ختمتك واقفة هنا'), findsOneWidget);
    expect(diary.pages('2026-12-23'), 1, reason: 'a bookmark is not reading');
  });

  testWidgets('finishing the last page closes the mushaf and starts again', (
    t,
  ) async {
    // Arrange
    diary.setMushafPage(mushafPages);
    await show(t);
    await open(t, 'القرآن');

    // Act
    await t.tap(find.text('كمّل القراءة'));
    await t.pump();
    await t.tap(find.text('قريت الصفحة'));
    await t.pump();

    // Assert
    expect(diary.mushafPage, 1);
    expect(diary.khatmas, 1);
    expect(find.text('ابدأ القراءة'), findsOneWidget);
    expect(find.textContaining('ختمت 1 قبل كده'), findsOneWidget);
  });

  testWidgets('the back key closes the mushaf before the app', (t) async {
    // Arrange
    await show(t);
    await open(t, 'القرآن');
    await t.tap(find.text('ابدأ القراءة'));
    await t.pump();

    // Act
    final handled = await t.binding.handlePopRoute();
    await t.pump();

    // Assert
    expect(handled, isTrue);
    expect(find.text('ختمتك'), findsOneWidget);
  });

  testWidgets('every page under more opens and the back key returns', (
    t,
  ) async {
    // Arrange
    await show(t);

    for (final m in More.values.where((m) => m != More.mosques)) {
      // Act
      await open(t, 'المزيد', m);
      final opened = find.byType(MorePage).evaluate().isEmpty;
      await t.binding.handlePopRoute();
      await t.pump();

      // Assert
      expect(opened, isTrue, reason: m.label);
      expect(find.byType(MorePage), findsOneWidget, reason: m.label);
    }
  });

  testWidgets('the compass tells which way to turn, and when to stop', (
    t,
  ) async {
    // Arrange
    final headings = StreamController<double>();
    addTearDown(headings.close);
    City? asked;
    await show(
      t,
      compass: (city) {
        asked = city;
        return headings.stream;
      },
    );
    await open(t, 'المزيد', More.qibla);

    // Act
    final texts = <double, String>{};
    for (final h in [90.0, 180.0, 134.0, 350.0]) {
      headings.add(h);
      await t.pump();
      await t.pump();
      texts[h] = t
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? '')
          .firstWhere((s) => s.contains('لِف') || s.contains('إنت في اتجاه'));
    }

    // Assert
    expect(asked!.name, 'القاهرة');
    expect(texts, {
      90.0: 'لِف يمين 46 درجة',
      180.0: 'لِف شمال 44 درجة',
      134.0: 'إنت في اتجاه القبلة',
      350.0: 'لِف يمين 146 درجة',
    });
  });

  testWidgets('the needle points where the text says, clockwise from the top', (
    t,
  ) async {
    // Arrange
    await show(t, compass: (_) => Stream.value(90));
    await open(t, 'المزيد', More.qibla);

    // Act
    await t.pump();
    final dynamic dial = t
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(QiblaPage),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((p) => p.painter)
        .firstWhere((p) => '${p.runtimeType}' == '_Dial');

    // Assert
    expect(dial.north * 180 / pi, closeTo(-90, .01));
    expect(dial.qibla * 180 / pi, closeTo(46, 1));
    expect(dial.facing, isFalse);
  });

  testWidgets('without a compass the angle from north is given', (t) async {
    // Arrange
    final compasses = <Compass?>[
      null,
      (_) => const Stream.empty(),
      (_) => Stream.error('sensor failed'),
    ];

    for (final compass in compasses) {
      await show(t, compass: compass);

      // Act
      await open(t, 'المزيد', More.qibla);
      await t.pump();

      // Assert
      expect(find.text('القبلة على 136 درجة من الشمال'), findsOneWidget);
      expect(find.textContaining('مفيهوش بوصلة'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('waiting for the compass is not taken for having none', (
    t,
  ) async {
    // Arrange
    final silent = StreamController<double>();
    addTearDown(silent.close);
    await show(t, compass: (_) => silent.stream);

    // Act
    await open(t, 'المزيد', More.qibla);
    await t.pump();

    // Assert
    expect(find.textContaining('مفيهوش بوصلة'), findsNothing);
  });

  test('the turn is the short way round', () {
    // Arrange
    const cases = [(10.0, 350.0), (350.0, 10.0), (90.0, 90.0)];

    // Act
    final turns = [
      for (final (qibla, heading) in cases) turnTo(qibla, heading),
    ];

    // Assert
    expect(turns, [20, -20, 0]);
  });

  testWidgets('tasbih is counted and kept for the day', (t) async {
    // Arrange
    diary.setTasbih('2026-12-23', 10);
    await show(t);
    await open(t, 'المزيد', More.tasbih);

    // Act
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('سبحان الله').last);
    }
    await t.pump();
    final shown = find.text('3').evaluate().length;
    await t.pump(const Duration(seconds: 1));
    final saved = diary.tasbih('2026-12-23');
    await t.tap(find.text('الحمد لله'));
    await t.pump();

    // Assert
    expect(shown, 1);
    expect(saved, 13);
    expect(find.text('تسبيحات النهارده: 13'), findsOneWidget);
    expect(find.text('0'), findsOneWidget, reason: 'a new phrase starts over');
  });

  testWidgets('tasbih fills a ring of 33 and shakes harder at its end', (
    t,
  ) async {
    // Arrange
    final shakes = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') shakes.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await show(t);
    await open(t, 'المزيد', More.tasbih);
    double? ring() => t
        .widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        )
        .value;

    // Act
    final rings = [ring()];
    for (var i = 1; i <= 34; i++) {
      await t.tap(find.text('سبحان الله').last);
      await t.pump();
      if (i == 1 || i >= 33) rings.add(ring());
    }

    // Assert
    expect(rings, [0, 1 / 33, 1, 1 / 33]);
    expect(shakes.indexOf('HapticFeedbackType.heavyImpact'), 32);
    expect(shakes.where((s) => s == 'HapticFeedbackType.heavyImpact'), [
      'HapticFeedbackType.heavyImpact',
    ]);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('starting the tasbih again keeps the total of the day', (
    t,
  ) async {
    // Arrange
    await show(t);
    await open(t, 'المزيد', More.tasbih);
    TextButton restart() => t.widget<TextButton>(
      find.ancestor(
        of: find.text('ابدأ من الأول'),
        matching: find.bySubtype<TextButton>(),
      ),
    );
    final before = restart().enabled;
    await t.tap(find.text('سبحان الله').last);
    await t.pump(const Duration(seconds: 1));

    // Act
    await t.tap(find.text('ابدأ من الأول'));
    await t.pump();

    // Assert
    expect(before, isFalse);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('تسبيحات النهارده: 1'), findsOneWidget);
    expect(restart().enabled, isFalse);
  });

  testWidgets('tasbih starts over at midnight', (t) async {
    // Arrange
    now = slotOf(Prayer.isha).at;
    diary.setTasbih('2026-12-23', 10);
    await zikray.tick();
    await show(t);
    await open(t, 'المزيد', More.tasbih);

    // Act
    now = now.add(const Duration(hours: 8));
    await zikray.tick();
    await t.pump();
    await t.tap(find.text('سبحان الله').last);
    await t.pump(const Duration(seconds: 1));

    // Assert
    expect(diary.tasbih('2026-12-23'), 10);
    expect(diary.tasbih('2026-12-24'), 1);
  });

  testWidgets('leaving right after a tap still keeps it', (t) async {
    // Arrange
    await show(t);
    await open(t, 'المزيد', More.tasbih);
    await t.tap(find.text('سبحان الله').last);

    // Act
    await open(t, 'اليوم');
    await t.pump();

    // Assert
    expect(diary.tasbih('2026-12-23'), 1);
  });

  testWidgets('the Hijri page has the date, occasions and the imsakiyya', (
    t,
  ) async {
    // Arrange
    diary.put('set.hijri', '1');
    await show(t, size: const Size(420, 2600));

    // Act
    await open(t, 'المزيد', More.hijri);

    // Assert
    expect(find.text('15 رجب 1448 هـ'), findsOneWidget);
    expect(find.text('الأربعاء 23 ديسمبر 2026'), findsOneWidget);
    expect(find.text('إمساكية رمضان 1448'), findsOneWidget);
    expect(find.text('أول رمضان'), findsOneWidget);
    // One day earlier than Umm al-Qura's 8 February 2027.
    expect(find.text('الأحد 7 فبراير'), findsOneWidget);
  });

  testWidgets('a picked date is converted, a cancelled one changes nothing', (
    t,
  ) async {
    // Arrange
    const label = 'حوّل تاريخ ميلادي لهجري';
    await show(t);
    await open(t, 'المزيد', More.hijri);
    Future<void> pick(String day, String button) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
      await t.tap(find.text(day).last);
      await t.pump();
      await t.tap(find.widgetWithText(TextButton, button));
      await t.pumpAndSettle();
    }

    // Act
    await pick('11', 'الإلغاء');
    final cancelled = find.textContaining('ديسمبر 2026:').evaluate().length;
    await pick('10', 'حسنًا');

    // Assert
    expect(cancelled, 0);
    expect(find.text('الخميس 10 ديسمبر 2026: 1 رجب 1448 هـ'), findsOneWidget);
  });

  testWidgets('today stands out in the imsakiyya', (t) async {
    // Arrange
    now = DateTime.utc(2027, 2, 10, 12);
    await zikray.tick();
    await show(t, size: const Size(420, 2600));

    // Act
    await open(t, 'المزيد', More.hijri);
    FontWeight? weight(String s) =>
        t.widget<Text>(find.text(s)).style?.fontWeight;

    // Assert
    expect(find.text('3 رمضان 1448 هـ'), findsOneWidget);
    expect(weight('الأربعاء 10 فبراير'), FontWeight.w800);
    expect(weight('الخميس 11 فبراير'), isNull);
  });

  testWidgets('nothing overflows on a small screen with large text', (t) async {
    // Arrange
    await show(t, size: const Size(340, 640), textScale: 1.5);

    // Act
    for (final tab in ['القرآن', 'الأذكار', 'المزيد']) {
      await open(t, tab);
    }
    for (final m in More.values.where((m) => m != More.mosques)) {
      await open(t, 'المزيد', m);
    }
    await open(t, 'القرآن');
    await t.tap(find.text('ابدأ القراءة'));
    await t.pump();

    // Assert
    expect(t.takeException(), isNull);
  });

  test('dates and distances read naturally', () {
    // Arrange
    const days = [0, 1, 2, 3, 10, 11];

    // Act
    final texts = days.map(daysText).toList();

    // Assert
    expect(texts, [
      'النهارده',
      'بكرة',
      'بعد يومين',
      'بعد 3 أيام',
      'بعد 10 أيام',
      'بعد 11 يوم',
    ]);
    expect(dateText(DateTime(2027, 1, 1)), 'الجمعة 1 يناير');
    expect(countdownText(const Duration(hours: 11, seconds: 9)), '11:00:09');
  });

  testWidgets('the mosques open a map, not a page', (t) async {
    // Arrange
    await show(t);

    // Act
    await open(t, 'المزيد', More.mosques);

    // Assert
    expect(mosques, 1);
    expect(find.byType(MorePage), findsOneWidget);
  });

  testWidgets('without a player there is no radio and nothing to hear', (
    t,
  ) async {
    // Arrange
    t.view
      ..physicalSize = const Size(420, 1400)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ZikrayApp(home: Panel(zikray: zikray)));

    // Act
    await open(t, 'المزيد');
    final radio = find.text(More.radio.label).evaluate().length;
    final map = find.text(More.mosques.label).evaluate().length;
    await open(t, 'القرآن');

    // Assert
    expect((radio, map), (0, 0));
    expect(find.byTooltip('اسمع سورة الفاتحة'), findsNothing);
    expect(find.text('الفاتحة'), findsOneWidget);
  });

  testWidgets('a surah plays from the list, with its controls on every tab', (
    t,
  ) async {
    // Arrange
    await show(t);
    await open(t, 'القرآن');
    final silent = find.byTooltip('اقفل التلاوة').evaluate().length;

    // Act
    await t.tap(find.byTooltip('اسمع سورة الفاتحة'));
    await t.pump();
    player.say('7/1', at: 0);
    await open(t, 'اليوم');
    await t.pump();
    await t.tap(find.byTooltip('وقّف'));
    await t.tap(find.byTooltip('السورة اللي بعدها'));
    await t.tap(find.byTooltip('السورة اللي قبلها'));

    // Assert
    expect(silent, 0);
    expect(player.tracks![player.start!].id, '7/1');
    expect(player.asked, ['pause', 'next', 'previous']);
  });

  testWidgets('the player bar says when the sound does not come', (t) async {
    // Arrange
    when(() => source.files(any())).thenThrow(Exception('offline'));
    await show(t);
    await open(t, 'القرآن');

    // Act
    await t.tap(find.byTooltip('اسمع سورة الفاتحة'));
    await t.pump();
    await t.pump();
    final told = find.text('ما اشتغلش. اتأكد من النت.').evaluate().length;
    await t.tap(find.byTooltip('اقفل التلاوة'));
    await t.pump();

    // Assert
    expect(told, 1);
    expect(find.byTooltip('اقفل التلاوة'), findsNothing);
  });

  testWidgets('while the sound is coming there is a spinner to stop', (
    t,
  ) async {
    // Arrange
    await show(t);

    // Act
    player.say('7/1', at: 0, playing: false, loading: true);
    await t.pump();

    // Assert
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byTooltip('شغّل'), findsNothing);
  });

  testWidgets('any reciter can be found and chosen', (t) async {
    // Arrange
    when(source.moreReciters).thenAnswer(
      (_) async => const [
        Reciter(
          'm9',
          'أحمد العجمي',
          style: 'حفص',
          server: 'https://cdn.example/',
          surahs: [1, 2],
        ),
        Reciter('m8', 'ماهر المعيقلي', server: 'https://cdn.example/'),
      ],
    );
    await show(t);
    await open(t, 'القرآن');
    await t.tap(find.text('مشاري راشد العفاسي'));
    await t.pumpAndSettle();

    // Act
    await t.enterText(find.byType(TextField).last, 'احمد');
    await t.pumpAndSettle();
    final found = find.textContaining('المعيقلي').evaluate().length;
    final part = find.text('حفص، 2 سورة').evaluate().length;
    await t.tap(find.text('أحمد العجمي'));
    await t.pumpAndSettle();

    // Assert
    expect((found, part), (0, 1));
    expect(listening.reciter.id, 'm9');
    expect(find.text('أحمد العجمي، حفص'), findsOneWidget);
  });

  testWidgets('offline the near reciters stay, and the rest can be retried', (
    t,
  ) async {
    // Arrange
    when(source.moreReciters).thenAnswer((_) async => throw Exception('off'));
    await show(t);
    await open(t, 'القرآن');
    await t.tap(find.text('مشاري راشد العفاسي'));
    await t.pumpAndSettle();
    final near = find.text('ياسر الدوسري').evaluate().length;
    await t.drag(find.text('ياسر الدوسري'), const Offset(0, -600));
    await t.pumpAndSettle();

    // Act
    when(source.moreReciters).thenAnswer(
      (_) async => const [
        Reciter('m8', 'ماهر المعيقلي', server: 'https://cdn.example/'),
      ],
    );
    await t.tap(find.text('جرّب تاني'));
    await t.pumpAndSettle();

    // Assert
    expect(near, 1);
    expect(find.text('ماهر المعيقلي'), findsOneWidget);
    expect(find.text('جرّب تاني'), findsNothing);
  });

  testWidgets('the radio lists the stations and tunes to one', (t) async {
    // Arrange
    when(source.stations).thenAnswer(
      (_) async => const [
        (name: 'إذاعة الحصري', url: 'https://radio.example/1'),
        (name: 'إذاعة التفسير', url: 'https://radio.example/2'),
      ],
    );
    await show(t);
    await open(t, 'المزيد', More.radio);
    await t.pumpAndSettle();

    // Act
    await t.enterText(find.byType(TextField), 'تفسير');
    await t.pump();
    final others = find.text('إذاعة الحصري').evaluate().length;
    await t.tap(find.text('إذاعة التفسير'));
    player.say('https://radio.example/2', at: 0);
    await t.pump();

    // Assert
    expect(others, 0);
    expect(player.tracks!.single.id, 'https://radio.example/2');
    expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
    expect(find.byTooltip('السورة اللي بعدها'), findsNothing);
  });

  Future<void> recite(WidgetTester t, String id, int at) async {
    await t.runAsync(() => player.report(id, at: at));
    await t.pumpAndSettle();
  }

  /// The span a verse is written in.
  TextSpan span(WidgetTester t, int surah, int number) {
    final words = verseWithNumber(surah, number).$1;
    TextSpan? found;
    for (final text in t.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((s) {
        if (s is TextSpan && s.text == words) found = s;
        return found == null;
      });
    }
    return found!;
  }

  testWidgets('the recited verse is marked and the page turns with it', (
    t,
  ) async {
    // Arrange
    when(() => source.verseTimes(any(), 2)).thenAnswer(
      (_) async => const [
        (verse: 5, from: Duration.zero, to: Duration(seconds: 2)),
        (verse: 6, from: Duration(seconds: 2), to: Duration(seconds: 4)),
      ],
    );
    diary.setMushafPage(2);
    await show(t);
    await open(t, 'القرآن');
    await t.tap(find.text('كمّل القراءة'));
    await t.pumpAndSettle();

    // Act
    await recite(t, '7/2', 0);
    final marked = span(t, 2, 5).style?.backgroundColor;
    final plain = span(t, 2, 4).style?.backgroundColor;
    await recite(t, '7/2', 2);

    // Assert
    expect(marked, isNotNull);
    expect(plain, isNull);
    expect(find.textContaining('صفحة 3'), findsOneWidget);
    expect(span(t, 2, 6).style?.backgroundColor, isNotNull);
  });

  testWidgets('a reader on another page is not pulled to the recitation', (
    t,
  ) async {
    // Arrange
    when(() => source.verseTimes(any(), 2)).thenAnswer(
      (_) async => const [
        (verse: 5, from: Duration.zero, to: Duration(seconds: 2)),
        (verse: 6, from: Duration(seconds: 2), to: Duration(seconds: 4)),
      ],
    );
    diary.setMushafPage(50);
    await show(t);
    await open(t, 'القرآن');
    await t.tap(find.text('كمّل القراءة'));
    await t.pumpAndSettle();

    // Act
    await recite(t, '7/2', 0);
    await recite(t, '7/2', 2);

    // Assert
    expect(find.textContaining('صفحة 50'), findsOneWidget);
  });

  testWidgets('the page button recites from its first verse', (t) async {
    // Arrange
    when(
      () => source.files(any()),
    ).thenAnswer((_) async => {2: 'https://a.example/2.mp3'});
    when(() => source.verseTimes(any(), 2)).thenAnswer(
      (_) async => const [
        (verse: 6, from: Duration(seconds: 30), to: Duration(seconds: 40)),
      ],
    );
    diary.setMushafPage(3);
    await show(t);
    await open(t, 'القرآن');
    await t.tap(find.text('كمّل القراءة'));
    await t.pumpAndSettle();

    // Act
    await t.tap(find.byTooltip('اسمع الصفحة'));
    await t.pump();

    // Assert
    expect(player.tracks!.single.id, '7/2');
    expect(player.from, const Duration(seconds: 30));
  });

  testWidgets('a tapped verse shows its meaning and plays from there', (
    t,
  ) async {
    // Arrange
    when(
      () => source.files(any()),
    ).thenAnswer((_) async => {1: 'https://a.example/1.mp3'});
    await show(t);
    await open(t, 'القرآن');
    await t.tap(find.text('ابدأ القراءة'));
    await t.pumpAndSettle();

    // Act
    (span(t, 1, 2).recognizer! as TapGestureRecognizer).onTap!();
    await t.pumpAndSettle();
    final meaning = find.text('المعنى').evaluate().length;
    await t.tap(find.text('اسمع من الآية دي'));
    await t.pumpAndSettle();

    // Assert
    expect(meaning, 1);
    verify(() => source.tafsir(1, 2)).called(1);
    expect(player.from, const Duration(seconds: 2));
    expect(find.text('المعنى'), findsNothing);
  });

  testWidgets('the khatma plan sets the daily pages', (t) async {
    // Arrange
    await show(t);
    await open(t, 'القرآن');

    // Act
    await t.tap(find.text('حدد هتختم في كام يوم'));
    await t.pumpAndSettle();
    await t.tap(find.text('30 يوم، 21 صفحة في اليوم'));
    await t.pumpAndSettle();
    await open(t, 'المزيد', More.settings);

    // Assert
    expect(diary.targetPages, 21);
    expect(find.text('21 (ختمة في 29 يوم)'), findsOneWidget);
  });

  testWidgets('leaving the khatma plan keeps the pages', (t) async {
    // Arrange
    await show(t);
    await open(t, 'القرآن');

    // Act
    await t.tap(find.text('حدد هتختم في كام يوم'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();

    // Assert
    expect(diary['set.pages'], isNull);
  });

  testWidgets('duas open by what is going on', (t) async {
    // Arrange
    await t.pumpWidget(
      DefaultAssetBundle(
        bundle: _Disk(),
        child: const ZikrayApp(home: Scaffold(body: DuasPage())),
      ),
    );
    await t.pump();
    await t.scrollUntilVisible(find.text('نزول المطر'), 100);
    await t.ensureVisible(find.text('نزول المطر'));
    await t.pump();

    // Act
    await t.tap(find.text('نزول المطر'));
    await t.pumpAndSettle();

    // Assert
    final rain = parseDuas(
      File('assets/adhkar/duas.txt').readAsStringSync(),
    ).singleWhere((g) => g.title == 'نزول المطر');
    expect(find.text(rain.duas.single.text), findsOneWidget);
  });

  Future<void> openStory(WidgetTester t, String prophet) async {
    await show(t);
    await open(t, 'المزيد', More.stories);
    await t.scrollUntilVisible(find.text(prophet), 100);
    await t.tap(find.text(prophet));
    await t.pumpAndSettle();
  }

  testWidgets('a passage of a story shows its verses with their tafsir', (
    t,
  ) async {
    // Arrange
    await openStory(t, 'إدريس');

    // Act
    await t.tap(find.text('من الآية 56 لحد 57'));
    await t.pumpAndSettle();

    // Assert
    verify(() => source.tafsirOf((surah: 19, from: 56, to: 57))).called(1);
    for (final v in [56, 57]) {
      final (text, number) = verseWithNumber(19, v);
      expect(find.textContaining('$text$number'), findsOneWidget);
    }
    expect(find.text('معنى الآيات'), findsOneWidget);
  });

  testWidgets('a passage opens the mushaf at its page', (t) async {
    // Arrange
    await openStory(t, 'يوسف');
    await t.tap(find.text('من الآية 4 لحد 101'));
    await t.pumpAndSettle();

    // Act
    await t.tap(find.byTooltip('افتح في المصحف'));
    await t.pumpAndSettle();

    // Assert
    expect(find.textContaining('صفحة 235'), findsOneWidget);
  });

  testWidgets('a passage without internet can be asked for again', (t) async {
    // Arrange
    when(
      () => source.tafsirOf(any()),
    ).thenAnswer((_) async => throw const SocketException('offline'));
    await openStory(t, 'إدريس');
    await t.tap(find.text('من الآية 56 لحد 57'));
    await t.pumpAndSettle();
    final offline = find.text('محتاج نت، وما قدرتش أوصل.').evaluate().length;
    when(() => source.tafsirOf(any())).thenAnswer(
      (_) async => [(verses: (surah: 19, from: 56, to: 57), text: 'رجع النت')],
    );

    // Act
    await t.tap(find.text('جرّب تاني'));
    await t.pumpAndSettle();

    // Assert
    expect(offline, 1);
    expect(find.text('رجع النت'), findsOneWidget);
    expect(find.text('محتاج نت، وما قدرتش أوصل.'), findsNothing);
  });

  testWidgets('back from a story leads to the prophets again', (t) async {
    // Arrange
    await openStory(t, 'إدريس');

    // Act
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();

    // Assert
    expect(find.text('آيات القصة وتفسيرها'), findsNothing);
    expect(find.text(More.stories.label), findsOneWidget);
    expect(find.text('نوح'), findsOneWidget);
  });

  /// The story of Idris is short enough to be read at once in a test.
  Future<List<TextSpan>> readIdris(
    WidgetTester t,
    Listening? listening, {
    String? instead,
  }) async {
    t.view
      ..physicalSize = const Size(420, 4000)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      DefaultAssetBundle(
        bundle: _Disk({'assets/stories/1.txt': ?instead}),
        child: ZikrayApp(
          home: Scaffold(
            body: StoriesPage(onOpen: (_) {}, listening: listening),
          ),
        ),
      ),
    );
    await t.tap(find.text('إدريس'));
    await t.pumpAndSettle();
    await t.tap(find.text('إدريس عليه السلام'));
    await t.pumpAndSettle();
    final spans = <TextSpan>[];
    for (final text in t.widgetList<RichText>(find.byType(RichText))) {
      text.text.visitChildren((s) {
        if (s is TextSpan && s.text != null) spans.add(s);
        return true;
      });
    }
    return spans;
  }

  testWidgets('a verse in a story opens with its tafsir', (t) async {
    // Arrange
    final spans = await readIdris(t, listening);
    final [first, second] = [
      for (final s in spans)
        if (s.recognizer != null) s,
    ].take(2).toList();

    // Act
    (second.recognizer! as TapGestureRecognizer).onTap!();
    await t.pumpAndSettle();

    // Assert
    expect(first.text, '﴿${verse(19, 56)}');
    expect(second.text, ' * ${verse(19, 57)}﴾');
    expect(find.text(verse(19, 57)), findsOneWidget);
    expect(find.text('المعنى'), findsOneWidget);
    verify(() => source.tafsir(19, 57)).called(1);
  });

  testWidgets('verses that open a paragraph share one pair of brackets', (
    t,
  ) async {
    // Act
    final spans = await readIdris(
      t,
      listening,
      instead:
          '# إدريس عليه السلام\n{112:1|أَحَدٌ * اللَّهُ الصَّمَدُ} انتهى\n',
    );

    // Assert
    expect(
      spans.map((s) => s.text),
      containsAllInOrder(['﴿أَحَدٌ', ' * اللَّهُ الصَّمَدُ﴾', ' انتهى']),
    );
  });

  testWidgets('a story can be read where nothing can recite', (t) async {
    // Act
    final spans = await readIdris(t, null);

    // Assert
    expect(spans.map((s) => s.text), contains('﴿${verse(19, 56)}'));
    expect(spans.where((s) => s.recognizer != null), isEmpty);
  });

  test('every story passage is in the mushaf', () {
    // Arrange
    final passages = [for (final s in stories) ...s.passages];

    // Act
    final wrong = passages.where(
      (p) => p.from < 1 || p.from > p.to || p.to > verseCount(p.surah),
    );

    // Assert
    expect(stories, hasLength(22));
    expect(wrong, isEmpty);
  });

  testWidgets('the names are found by name or by meaning', (t) async {
    // Arrange
    await show(t);
    await open(t, 'المزيد', More.names);

    // Act
    await t.enterText(find.byType(TextField), 'الرحمن');
    await t.pump();

    // Assert
    expect(find.text('الملك'), findsNothing);
    expect(find.text('الرحمن'), findsWidgets);
  });

  testWidgets('the fasting and night reminders have their switches', (t) async {
    // Arrange
    await show(t);
    await open(t, 'المزيد', More.settings);

    // Act
    await t.tap(find.text('فكّرني بصيام السنة'));
    await t.tap(find.text('فكّرني بقيام الليل'));
    await t.pump();

    // Assert
    expect((diary.fasting, diary.qiyam), (false, true));
  });

  testWidgets('bedtime adhkar have their own tab', (t) async {
    // Arrange
    await show(t);
    await open(t, 'الأذكار');

    // Act
    await t.tap(find.widgetWithText(ChoiceChip, 'النوم'));
    await t.pump();

    // Assert
    expect(find.text('باقي 12 من 12'), findsOneWidget);
  });
}

/// The real assets, without waiting for them.
class _Disk extends CachingAssetBundle {
  _Disk([this.instead = const {}]);
  final Map<String, String> instead;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(switch (instead[key]) {
        final text? => utf8.encode(text),
        null => File(key).readAsBytesSync(),
      });
}
