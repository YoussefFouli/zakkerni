import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/cloud.dart';
import 'package:zikray/ui/app.dart';
import 'package:zikray/ui/cloud_card.dart';

import 'helpers.dart';

void main() {
  setUpAll(setUpZones);

  late FakeBox box;
  late Cloud cloud;

  Future<void> show(WidgetTester t) => t.pumpWidget(
    ZikrayApp(
      home: Scaffold(body: CloudCard(cloud: cloud)),
    ),
  );

  setUp(() {
    box = FakeBox();
    cloud = Cloud(memoryDiary(), box, clock: () => cairo(10, 5));
  });

  testWidgets('signing in shows the account and the time of the backup', (
    t,
  ) async {
    // Arrange
    await show(t);
    expect(find.textContaining('على الموبايل ده بس'), findsOneWidget);

    // Act
    await t.tap(find.text('الدخول بحساب Google'));
    await t.pumpAndSettle();

    // Assert
    expect(find.textContaining('user@example.com'), findsOneWidget);
    expect(
      find.textContaining('آخر نسخة: الأربعاء 23 ديسمبر، 10:05 ص'),
      findsOneWidget,
    );
    expect(find.text('الدخول بحساب Google'), findsNothing);
  });

  testWidgets('while working it shows progress and takes no taps', (t) async {
    // Arrange
    await cloud.signIn();
    box.gate = Completer();
    await show(t);

    // Act
    await t.tap(find.text('انسخ دلوقتي'));
    await t.pump();

    // Assert
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    for (final b in t.widgetList<ButtonStyleButton>(
      find.bySubtype<ButtonStyleButton>(),
    )) {
      expect(b.enabled, isFalse);
    }

    // Act
    box.gate!.complete();
    await t.pumpAndSettle();

    // Assert
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('a failed backup says what to do, until one works', (t) async {
    // Arrange
    await cloud.signIn();
    box.error = Exception('offline');
    await show(t);
    expect(find.textContaining('ما تمش'), findsNothing);

    // Act
    await t.tap(find.text('انسخ دلوقتي'));
    await t.pumpAndSettle();

    // Assert
    expect(find.text('ما تمش. اتأكد من النت وجرب تاني.'), findsOneWidget);

    // Act
    box.error = null;
    await t.tap(find.text('انسخ دلوقتي'));
    await t.pumpAndSettle();

    // Assert
    expect(find.textContaining('ما تمش'), findsNothing);
  });

  testWidgets('signing out goes back to the invitation', (t) async {
    // Arrange
    await cloud.signIn();
    await show(t);

    // Act
    await t.tap(find.text('خروج'));
    await t.pumpAndSettle();

    // Assert
    expect(box.stored, isNotNull);
    expect(find.text('الدخول بحساب Google'), findsOneWidget);
  });

  testWidgets('erasing asks first', (t) async {
    // Arrange
    await cloud.signIn();
    await show(t);

    // Act
    await t.tap(find.text('امسح النسخة'));
    await t.pumpAndSettle();
    await t.tap(find.text('لأ'));
    await t.pumpAndSettle();

    // Assert
    expect(box.stored, isNotNull);

    // Act
    await t.tap(find.text('امسح النسخة'));
    await t.pumpAndSettle();
    await t.tap(find.text('امسح'));
    await t.pumpAndSettle();

    // Assert
    expect(box.stored, isNull);
    expect(find.text('الدخول بحساب Google'), findsOneWidget);
  });
}
