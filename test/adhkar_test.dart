import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/adhkar.dart';
import 'package:zikray/prayers.dart';

import 'helpers.dart';

void main() {
  List<int> ids(List<Zikr> l) => l.map((z) => z.id).toList();

  test('hasbiya Allah is repeated seven times', () {
    // Arrange
    final adhkar = realAdhkar();

    // Act
    final counts = [
      for (final p in [Period.morning, Period.evening])
        adhkar[p]!.singleWhere((z) => z.id == 83).count,
    ];

    // Assert
    expect(counts, [7, 7]);
  });

  test('evening wording replaces morning wording', () {
    // Arrange
    final evening = realAdhkar()[Period.evening]!;

    // Act
    final opening = evening.singleWhere((z) => z.id == 77).text;

    // Assert
    expect(opening, startsWith('أَمْسَيْنَا'));
    expect(evening.any((z) => z.text.startsWith('أَصْبَحْ')), isFalse);
  });

  test('morning only and evening only adhkar stay in their period', () {
    // Arrange
    final adhkar = realAdhkar();

    // Act
    final morning = ids(adhkar[Period.morning]!);
    final evening = ids(adhkar[Period.evening]!);

    // Assert
    expect(morning, containsAll([93, 94, 95]));
    expect(morning, isNot(contains(97)));
    expect(evening, contains(97));
    expect(evening, isNot(anyElement(isIn([93, 94, 95]))));
  });

  test('Quran is told apart from other adhkar', () {
    // Arrange
    final morning = realAdhkar()[Period.morning]!;

    // Act
    final quran = ids(morning.where((z) => z.isQuran).toList());

    // Assert
    expect(quran, [75, 76]);
  });

  test('after prayer extras appear only for the prayers they belong to', () {
    // Arrange
    final adhkar = realAdhkar();

    // Act
    final extras = {
      for (final p in Prayer.values)
        p: ids(
          afterPrayer(adhkar, p),
        ).where((i) => i == 72 || i == 73).toList(),
    };

    // Assert
    expect(extras[Prayer.fajr], [72, 73]);
    expect(extras[Prayer.maghrib], [72]);
    expect(extras[Prayer.dhuhr], isEmpty);
    expect(extras[Prayer.asr], isEmpty);
    expect(extras[Prayer.isha], isEmpty);
    expect(ids(afterPrayer(adhkar, Prayer.dhuhr)), hasLength(11));
  });

  test('a malformed line is refused instead of shown wrong', () {
    // Arrange
    const raw = '1|3|ok\n2|missing count';

    // Act
    List<Zikr> act() => parseAdhkar(raw);

    // Assert
    expect(act, throwsFormatException);
  });

  test('no text uses the end of ayah sign, Android draws it as a box', () {
    // Arrange
    final all = realAdhkar().values.expand((list) => list);

    // Act
    final boxed = all.where((z) => z.text.contains('\u06DD'));

    // Assert
    expect(boxed.map((z) => z.id), isEmpty);
  });

  test('every group has its adhkar, each once and with a count', () {
    // Arrange
    final adhkar = realAdhkar();

    // Act
    final sizes = {for (final p in Period.values) p: adhkar[p]!.length};

    // Assert
    expect(sizes, {
      Period.morning: 23,
      Period.evening: 20,
      Period.after: 13,
      Period.sleep: 12,
      Period.anytime: 19,
    });
    for (final list in adhkar.values) {
      expect(ids(list).toSet(), hasLength(list.length));
      expect(list.every((z) => z.count > 0 && z.text.isNotEmpty), isTrue);
    }
  });

  test('duas are grouped by what is going on', () {
    // Arrange
    final raw = File('assets/adhkar/duas.txt').readAsStringSync();

    // Act
    final groups = parseDuas(raw);

    // Assert
    expect(groups, hasLength(31));
    expect(groups.first.title, 'الاستيقاظ من النوم');
    expect(ids(groups.first.duas), [1, 2, 3, 4]);
    final sick = groups.singleWhere((g) => g.title == 'زيارة المريض');
    expect(sick.duas.map((z) => (z.id, z.count)), [(147, 1), (148, 7)]);
    expect(groups.every((g) => g.duas.isNotEmpty), isTrue);
  });

  test('no text is left with the marks of its source', () {
    // Arrange
    final texts = [
      for (final list in realAdhkar().values) ...list.map((z) => z.text),
      for (final g in parseDuas(
        File('assets/adhkar/duas.txt').readAsStringSync(),
      ))
        ...g.duas.map((z) => z.text),
    ];

    // Act
    final odd = texts.where(
      (t) => t.contains('((') || t.contains('))') || t.contains('ــ'),
    );

    // Assert
    expect(odd, isEmpty);
  });
}
