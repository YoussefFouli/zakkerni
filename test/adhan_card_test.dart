import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/diary.dart';
import 'package:zikray/prayers.dart';
import 'package:zikray/ui/adhan_card.dart';
import 'package:zikray/ui/app.dart';

import 'helpers.dart';

void main() {
  late Diary diary;
  late List<Prayer> tried;
  late int openedSettings;
  late int stopped;
  setUp(() {
    diary = memoryDiary();
    tried = [];
    openedSettings = 0;
    stopped = 0;
  });

  Future<void> show(WidgetTester t) => t.pumpWidget(
    ZikrayApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AdhanCard(
            diary: diary,
            onTry: tried.add,
            onStop: () => stopped++,
            onAppSettings: () => openedSettings++,
          ),
        ),
      ),
    ),
  );

  testWidgets('the adhan is heard on a silent phone until told otherwise', (
    t,
  ) async {
    // Arrange
    await show(t);
    final before = diary.adhanOnSilent;

    // Act
    await t.tap(find.text('حتى لو الموبايل صامت'));
    await t.pump();
    final off = diary.adhanOnSilent;
    await t.tap(find.text('حتى لو الموبايل صامت'));
    await t.pump();

    // Assert
    expect((before, off, diary.adhanOnSilent), (true, false, true));
  });

  testWidgets('without the adhan there is no question about a silent phone', (
    t,
  ) async {
    // Arrange
    await show(t);

    // Act
    await t.tap(find.text('الأذان'));
    await t.pump();
    final off = diary.adhan;
    final asked = find.text('حتى لو الموبايل صامت').evaluate().length;
    await t.tap(find.text('الأذان'));
    await t.pump();

    // Assert
    expect((off, asked), (false, 0));
    expect(diary.adhan, isTrue);
    expect(find.text('حتى لو الموبايل صامت'), findsOneWidget);
  });

  testWidgets('the adhan of each prayer can be tried', (t) async {
    // Arrange
    await show(t);

    // Act
    for (final p in Prayer.values) {
      await t.tap(find.byTooltip('اسمع أذان ${p.label}'));
    }

    // Assert
    expect(tried, Prayer.values);
    expect(stopped, 0);
  });

  testWidgets('a tried adhan can be stopped in the same place', (t) async {
    // Arrange
    await show(t);
    await t.tap(find.byTooltip('اسمع أذان الفجر'));

    // Act
    await t.tap(find.text('وقّف'));

    // Assert
    expect(tried, [Prayer.fajr]);
    expect(stopped, 1);
  });

  testWidgets('a late adhan leads to the settings of the phone', (t) async {
    // Arrange
    await show(t);

    // Act
    await t.tap(find.text('الأذان بيتأخر أو ما بيأذنش؟'));

    // Assert
    expect(openedSettings, 1);
  });
}
