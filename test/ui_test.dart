import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/adhkar.dart';
import 'package:zikray/diary.dart';
import 'package:zikray/prayers.dart';
import 'package:zikray/zikray.dart';
import 'package:zikray/ui/app.dart';
import 'package:zikray/ui/bubble.dart';
import 'package:zikray/ui/floating.dart';
import 'package:zikray/ui/palette.dart';
import 'package:zikray/ui/panel.dart';
import 'package:zikray/ui/texts.dart';

import 'helpers.dart';

void main() {
  setUpAll(setUpZones);

  late Diary diary;
  late DateTime now;
  setUp(() {
    diary = memoryDiary();
    now = slotOf(Prayer.asr).at;
  });

  Zikray make() {
    final zikray = Zikray(
      diary,
      realAdhkar(),
      speaker: quietSpeaker(),
      clock: () => now,
    );
    addTearDown(zikray.dispose);
    return zikray;
  }

  Future<void> show(WidgetTester tester, Zikray zikray, Widget home) async {
    tester.view
      ..physicalSize = const Size(420, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ZikrayApp(home: home));
    await tester.pump();
  }

  testWidgets('ticking the due prayer opens the after prayer adhkar', (
    t,
  ) async {
    // Arrange
    final zikray = make();
    await show(t, zikray, Panel(zikray: zikray));

    // Act
    await t.tap(find.text('صليت العصر'));
    await t.pump();

    // Assert
    expect(diary.mark(slotOf(Prayer.asr)), Mark.onTime);
    expect(find.text('باقي 11 من 11'), findsOneWidget);
  });

  testWidgets('a prayer that has not come yet cannot be ticked', (t) async {
    // Arrange
    final zikray = make();
    await show(t, zikray, Panel(zikray: zikray));

    // Act
    await t.tap(find.widgetWithText(CheckboxListTile, 'العشاء'));
    await t.pump();

    // Assert
    expect(diary.mark(slotOf(Prayer.isha)), Mark.none);
  });

  testWidgets('tapping a zikr counts it down', (t) async {
    // Arrange
    final zikray = make();
    await show(t, zikray, Panel(zikray: zikray, startOnAdhkar: Period.after));
    final first = zikray.session(Period.after).$2.first;

    // Act
    await t.tap(find.text(first.text));
    await t.pump();

    // Assert
    expect(zikray.remaining(Period.after, first), 2);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a missed prayer can be made up from the week', (t) async {
    // Arrange
    final zikray = make();
    await show(t, zikray, Panel(zikray: zikray));
    await t.tap(find.text('المزيد'));
    await t.pump();
    await t.tap(find.text('متابعة الصلاة'));
    await t.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 3),
    );

    // Act
    await t.tap(find.byTooltip('الظهر: لسه').last);
    await t.pump();

    // Assert
    expect(diary.mark(slotOf(Prayer.dhuhr)), Mark.late);
    expect(find.byTooltip('الظهر: قضاء'), findsOneWidget);
  });

  testWidgets('choosing a city changes the times', (t) async {
    // Arrange
    final zikray = make();
    await show(t, zikray, Panel(zikray: zikray));
    await t.tap(find.text('المزيد'));
    await t.pump();
    await t.tap(find.text('الإعدادات'));
    await t.pump(const Duration(seconds: 1));

    // Act
    await t.tap(find.text('القاهرة'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('أسوان').last);
    await t.pump(const Duration(seconds: 1));

    // Assert
    expect(diary.city.name, 'أسوان');
    expect(zikray.companion.clock.city.name, 'أسوان');
  });

  testWidgets('tarawih and witr are ticked from the bubble', (t) async {
    // Arrange
    final isha = ishaIn2027(2, 8);
    diary.setPrayed(isha, isha.at);
    Future<List<Sunnah>> tickAt(int minutes) async {
      now = isha.at.add(Duration(minutes: minutes));
      final zikray = make();
      await zikray.tick();
      await show(t, zikray, Bubble(zikray: zikray, onOpenAdhkar: (_) {}));
      await t.tap(find.text('صليت'));
      return [
        for (final s in Sunnah.values)
          if (diary.sunnahDone(isha, s)) s,
      ];
    }

    // Act
    final first = await tickAt(30);
    final second = await tickAt(105);

    // Assert
    expect(first, [Sunnah.tarawih]);
    expect(second, [Sunnah.tarawih, Sunnah.shaf, Sunnah.witr]);
  });

  testWidgets('the bubble answers and thanks', (t) async {
    // Arrange
    final zikray = make();
    await zikray.tick();
    final opened = <Period>[];
    await show(
      t,
      zikray,
      ListenableBuilder(
        listenable: zikray,
        builder: (_, _) => Floating(
          zikray: zikray,
          bubble: zikray.bubbleOpen,
          onTap: () {},
          onOpenAdhkar: opened.add,
        ),
      ),
    );

    // Act
    await t.tap(find.text('صليت'));
    await t.pump();
    await t.tap(find.text('الأذكار'));

    // Assert
    expect(find.text('تقبّل الله'), findsOneWidget);
    expect(opened, [Period.after]);
  });

  testWidgets('tapping the robot shows the five prayer times and the adhkar', (
    t,
  ) async {
    // Arrange
    final zikray = make();
    await zikray.tick();
    zikray.dismiss();
    final opened = <Period>[];
    final size = floatingSize(zikray, bubble: true);
    await show(
      t,
      zikray,
      Align(
        child: SizedBox.fromSize(
          size: size,
          child: Floating(
            zikray: zikray,
            bubble: true,
            onTap: () {},
            onOpenAdhkar: opened.add,
          ),
        ),
      ),
    );

    // Act
    await t.tap(find.text('الأذكار'));

    // Assert
    expect(find.text('الصلاة الجاية المغرب'), findsOneWidget);
    for (final s in zikray.companion.clock.day(zikray.now)) {
      expect(find.text(s.prayer.label), findsOneWidget);
      expect(find.text(clockText(s.at)), findsOneWidget);
    }
    expect(find.text('صليت'), findsOneWidget);
    expect(opened, [Period.evening]);
    final list = t.state<ScrollableState>(find.byType(Scrollable));
    expect(list.position.maxScrollExtent, 0, reason: 'all times fit');
  });

  testWidgets('the window grows only while there is a bubble', (t) async {
    // Arrange
    final zikray = make();
    await zikray.tick();

    // Act
    final open = floatingSize(zikray, bubble: zikray.bubbleOpen);
    zikray.dismiss();
    final closed = floatingSize(zikray, bubble: zikray.bubbleOpen);

    // Assert
    expect(closed, robotBox);
    expect(open.height, greaterThan(robotBox.height + 150));
  });

  test('each prayer time has its own colours and sunrise starts the day', () {
    // Arrange
    final clock = PrayerClock(cities.first);

    // Act
    final phases = [
      for (final p in Prayer.values) phaseAt(clock, clock.now(slotOf(p).at)),
    ];
    final sunrise = phaseAt(clock, clock.sunrise(cairo(12, 0)));

    // Assert
    expect(phases, Phase.values);
    expect(sunrise, Phase.day);
  });

  test('text and buttons keep a readable contrast, light and dark', () {
    // Arrange
    double contrast(Color a, Color b) {
      final l = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (l[1] + .05) / (l[0] + .05);
    }

    for (final brightness in Brightness.values) {
      // Act
      final s = themeFor(brightness).colorScheme;

      // Assert
      final why = '$brightness';
      expect(contrast(s.onSurface, s.surface), greaterThan(7), reason: why);
      expect(contrast(s.onPrimary, s.primary), greaterThan(4.5), reason: why);
      expect(contrast(s.primary, s.surface), greaterThan(4.5), reason: why);
      expect(contrast(s.tertiary, s.surface), greaterThan(4.5), reason: why);
      expect(
        contrast(s.onSurfaceVariant, s.primaryContainer),
        greaterThan(4.5),
        reason: why,
      );
    }
    for (final sky in [deepGreen, for (final p in Phase.values) p.sky]) {
      expect(contrast(Colors.white, sky), greaterThan(4.5), reason: '$sky');
      expect(contrast(gold, sky), greaterThan(4.5), reason: '$sky');
    }
  });

  test('clock and countdown texts', () {
    // Arrange
    final times = [cairo(0, 5), cairo(12, 0), cairo(17, 30)];

    // Act
    final texts = times.map(clockText).toList();

    // Assert
    expect(texts, ['12:05 ص', '12:00 م', '5:30 م']);
    expect(leftText(const Duration(minutes: 125)), '2 س و5 د');
    expect(leftText(const Duration(hours: 2)), '2 س');
    expect(leftText(Duration.zero), '0 د');
    expect(leftText(const Duration(seconds: 61)), '2 د');
  });

  testWidgets('Cairo is the face of the app but never of the scripture', (
    t,
  ) async {
    // Arrange
    final zikray = make();
    String? family(String text) {
      final rich = t.widget<RichText>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );
      return rich.text.style?.fontFamily;
    }

    // Act
    await show(t, zikray, Panel(zikray: zikray, startOnAdhkar: Period.after));
    final zikr = family(zikray.session(Period.after).$2.first.text);
    final label = family('الأذكار');

    // Assert
    expect(zikr, scripture.fontFamily);
    expect(label, 'Cairo');
  });

  testWidgets('the font file is in the app', (t) async {
    // Arrange
    const path = 'assets/fonts/Cairo.ttf';

    // Act
    final manifest = await rootBundle.loadString('FontManifest.json');
    final size = await t.runAsync(() async {
      return (await rootBundle.load(path)).lengthInBytes;
    });

    // Assert
    expect(manifest, contains('"family":"Cairo"'));
    expect(manifest, contains(path));
    expect(size, greaterThan(500000));
  });
}
