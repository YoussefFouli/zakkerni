import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/cloud.dart';
import 'package:zikray/diary.dart';
import 'package:zikray/ui/app.dart';
import 'package:zikray/ui/cloud_card.dart';
import 'package:zikray/ui/welcome.dart';

import 'helpers.dart';

void main() {
  setUpAll(setUpZones);

  late Diary diary;
  late FakeBox box;
  late List<bool> robot;
  setUp(() {
    diary = memoryDiary();
    box = FakeBox();
    robot = [];
  });

  Future<void> show(WidgetTester t, {bool firebase = true}) => t.pumpWidget(
    ZikrayApp(
      home: Welcome(
        cloud: firebase ? Cloud(diary, box) : null,
        onDone: robot.add,
      ),
    ),
  );

  testWidgets('after signing in only the robot is left to allow', (t) async {
    // Arrange
    await show(t);

    // Act
    await t.tap(find.text('الدخول بحساب Google'));
    await t.pump();
    await t.pump();
    await t.tap(find.text('فعّل الروبوت'));

    // Assert
    expect(box.stored, isNotNull);
    expect(robot, [true]);
  });

  testWidgets('signing in can wait, and so can the robot', (t) async {
    // Arrange
    await show(t);

    // Act
    await t.tap(find.text('كمّل من غير حساب'));
    await t.pump();
    await t.tap(find.text('مش دلوقتي'));

    // Assert
    expect(box.exchanges, 0);
    expect(robot, [false]);
  });

  testWidgets('backing out of the account sheet stays on the sign in', (
    t,
  ) async {
    // Arrange
    box.accepts = false;
    await show(t);

    // Act
    await t.tap(find.text('الدخول بحساب Google'));
    await t.pump();
    await t.pump();

    // Assert
    expect(find.text('كمّل من غير حساب'), findsOneWidget);
    expect(find.text(cloudFailed), findsNothing);
  });

  testWidgets('offline says so and lets the user try again', (t) async {
    // Arrange
    box.error = Exception('offline');
    await show(t);

    // Act
    await t.tap(find.text('الدخول بحساب Google'));
    await t.pump();
    await t.pump();
    final told = find.text(cloudFailed).evaluate().length;
    box.error = null;
    await t.tap(find.text('الدخول بحساب Google'));
    await t.pump();
    await t.pump();

    // Assert
    expect(told, 1);
    expect(find.text('فعّل الروبوت'), findsOneWidget);
  });

  testWidgets('whoever is signed in already, or cannot be, is not asked', (
    t,
  ) async {
    // Arrange
    box.email = 'user@example.com';

    // Act
    await show(t);
    final signedIn = find.text('فعّل الروبوت').evaluate().length;
    await t.pumpWidget(const SizedBox());
    await show(t, firebase: false);

    // Assert
    expect(signedIn, 1);
    expect(find.text('فعّل الروبوت'), findsOneWidget);
  });
}
