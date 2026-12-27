import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/cloud.dart';
import 'package:zikray/diary.dart';

import 'helpers.dart';

void main() {
  setUpAll(setUpZones);

  late Diary diary;
  late FakeBox box;
  late Cloud cloud;
  late final at = cairo(10, 5);

  setUp(() {
    diary = memoryDiary();
    box = FakeBox();
    cloud = Cloud(diary, box, clock: () => at);
  });

  test(
    'signing in brings back the old backup and adds this phone to it',
    () async {
      // Arrange
      final oldPhone = memoryDiary()..setPages('2026-12-20', 7);
      box.stored = oldPhone.exportShared();
      diary.setPages('2026-12-23', 3);

      // Act
      await cloud.signIn();

      // Assert
      expect(cloud.email, 'user@example.com');
      expect(diary.pages('2026-12-20'), 7);
      final saved = memoryDiary()..importShared(box.stored!);
      expect(saved.pages('2026-12-20'), 7);
      expect(saved.pages('2026-12-23'), 3);
      expect(cloud.savedAt, at);
      expect((cloud.working, cloud.failed), (false, false));
    },
  );

  test('the first backup of an account starts from an empty box', () async {
    // Arrange
    diary.setPages('2026-12-23', 3);

    // Act
    await cloud.signIn();

    // Assert
    expect(box.stored, diary.exportShared(settings: true));
  });

  test('backing out of the sign in sends nothing and is no failure', () async {
    // Arrange
    box.accepts = false;

    // Act
    await cloud.signIn();

    // Assert
    expect(box.exchanges, 0);
    expect(cloud.savedAt, isNull);
    expect(cloud.failed, isFalse);
  });

  test('nothing leaves the phone while signed out', () async {
    // Arrange
    diary.setPages('2026-12-23', 3);

    // Act
    await cloud.backUp();

    // Assert
    expect(box.exchanges, 0);
    expect(box.stored, isNull);
  });

  test('usage numbers stop when the user turns them off', () {
    // Arrange
    expect(diary.stats, isTrue);

    // Act
    diary.put('set.stats', '0');

    // Assert
    expect(diary.stats, isFalse);
  });

  test('settings go with the account, the phone\'s own keys do not', () async {
    // Arrange
    diary
      ..put('set.city', 'أسوان')
      ..put('set.stats', '0')
      ..put('set.last', 'call.x');

    // Act
    await cloud.signIn();

    // Assert
    final keys = (jsonDecode(box.stored!) as Map).keys;
    expect(keys.where((k) => '$k'.startsWith('set.')), ['set.city']);
    final newPhone = memoryDiary();
    await Cloud(newPhone, box, clock: () => at).signIn();
    expect(newPhone.city.name, 'أسوان');
    expect(newPhone.stats, isTrue);
  });

  test('a second account on this phone finds only its own', () async {
    // Arrange
    diary.setPages('2026-12-23', 3);
    await cloud.signIn();
    await cloud.signOut();
    box
      ..account = 'other@example.com'
      ..stored = null;

    // Act
    await cloud.signIn();

    // Assert
    expect(cloud.failed, isFalse);
    expect(diary.pages('2026-12-23'), 0);
    final saved = memoryDiary()..importShared(box.stored!);
    expect(saved.pages('2026-12-23'), 0);
  });

  test('erasing the account lets the next one take over the diary', () async {
    // Arrange
    diary.setPages('2026-12-23', 3);
    await cloud.signIn();
    await cloud.erase();
    box.account = 'new@example.com';

    // Act
    await cloud.signIn();

    // Assert
    expect(diary.pages('2026-12-23'), 3);
    expect(box.stored, contains('quran.2026-12-23'));
  });

  test('offline keeps the last time, and the next try works', () async {
    // Arrange
    await cloud.signIn();
    var now = cairo(12, 0);
    cloud = Cloud(diary, box, clock: () => now);
    box.error = Exception('offline');

    // Act
    await cloud.backUp();

    // Assert
    expect(cloud.failed, isTrue);
    expect(cloud.working, isFalse);
    expect(cloud.savedAt, at);

    // Act
    box.error = null;
    now = cairo(12, 30);
    await cloud.backUp();

    // Assert
    expect(cloud.failed, isFalse);
    expect(cloud.savedAt, cairo(12, 30));
  });

  test('a backup that cannot be read is not written over', () async {
    // Arrange
    box.stored = 'broken';

    // Act
    await cloud.signIn();

    // Assert
    expect(cloud.failed, isTrue);
    expect(box.stored, 'broken');
    expect(cloud.savedAt, isNull);
  });

  test('a second request waits its turn out', () async {
    // Arrange
    await cloud.signIn();
    box.gate = Completer();
    final states = <bool>[];
    cloud.addListener(() => states.add(cloud.working));

    // Act
    final first = cloud.backUp();
    await cloud.backUp();
    box.gate!.complete();
    await first;

    // Assert
    expect(box.exchanges, 2);
    expect(states, [true, false]);
  });

  test('signing out forgets the time and keeps the diary', () async {
    // Arrange
    diary.setPages('2026-12-23', 3);
    await cloud.signIn();

    // Act
    await cloud.signOut();

    // Assert
    expect(cloud.email, isNull);
    expect(cloud.savedAt, isNull);
    expect(diary.pages('2026-12-23'), 3);
    expect(box.stored, isNotNull);
  });

  test('erasing removes the backup and keeps the diary', () async {
    // Arrange
    diary.setPages('2026-12-23', 3);
    await cloud.signIn();

    // Act
    await cloud.erase();

    // Assert
    expect(box.stored, isNull);
    expect(cloud.email, isNull);
    expect(cloud.savedAt, isNull);
    expect(diary.pages('2026-12-23'), 3);
  });

  test('an erase that fails says so and keeps the time', () async {
    // Arrange
    await cloud.signIn();
    box.error = Exception('offline');

    // Act
    await cloud.erase();

    // Assert
    expect(cloud.failed, isTrue);
    expect(cloud.savedAt, at);
  });
}
