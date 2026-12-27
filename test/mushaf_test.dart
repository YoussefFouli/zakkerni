import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/mushaf.dart';

void main() {
  test('the whole Quran is there: 114 surahs and 6236 verses', () {
    // Arrange
    final counts = [for (var s = 1; s <= surahCount; s++) verseCount(s)];

    // Act
    final empty = [
      for (var s = 1; s <= surahCount; s++)
        for (var v = 1; v <= verseCount(s); v++)
          if (verse(s, v).trim().isEmpty) (s, v),
    ];

    // Assert
    expect(counts.reduce((a, b) => a + b), 6236);
    expect(empty, isEmpty);
  });

  test('the basmala is a verse only in al-Fatiha', () {
    // Arrange
    final start = basmala.split(' ').first;

    // Act
    final withBasmala = [
      for (var s = 1; s <= surahCount; s++)
        if (verse(s, 1).startsWith(start)) s,
    ];

    // Assert
    expect(withBasmala, [1]);
    expect(verse(2, 1), 'الم');
    expect(verse(9, 1), startsWith('بَرَاءَةٌ'));
    expect(verse(112, 1), startsWith('قُلْ هُوَ'));
    // Inside a verse it stays, as in Solomon's letter.
    expect(verse(27, 30), contains(basmala));
    expect([1, 2, 9].map(opensWithBasmala), [false, true, false]);
  });

  test('the pages cover every verse once and in order', () {
    // Arrange
    final expected = [
      for (var s = 1; s <= surahCount; s++)
        for (var v = 1; v <= verseCount(s); v++) (s, v),
    ];

    // Act
    final seen = [
      for (var page = 1; page <= mushafPages; page++)
        for (final p in partsOf(page))
          for (var v = p.from; v <= p.to; v++) (p.surah, v),
    ];

    // Assert
    expect(seen, expected);
  });

  test('surahs, pages and juz match the Madinah print', () {
    // Arrange
    const baqarah = 2, mulk = 67, nas = 114;

    // Act
    final pages = [baqarah, mulk, nas].map((s) => pageOf(s, 1)).toList();

    // Assert
    expect(pages, [2, 562, 604]);
    expect([1, 22, 562, 604].map(juzOf), [1, 2, 29, 30]);
    expect(isMakki(mulk), isTrue);
    expect(isMakki(baqarah), isFalse);
    expect(surahName(baqarah), 'البقرة');
  });

  test('a surah is found however its hamza, ta and marks are typed', () {
    // Arrange
    const queries = ['البَقَره', 'الاعراف', 'إخلاص', 'زز'];

    // Act
    final found = queries.map(findSurahs).toList();

    // Assert
    expect(found, [
      [2],
      [7],
      [112],
      <int>[],
    ]);
    expect(findSurahs(''), hasLength(surahCount));
  });

  test('the verse of the day stays for the day and changes the next', () {
    // Arrange
    final day = DateTime(2026, 12, 23, 1);

    // Act
    final morning = verseOfDay(day);
    final night = verseOfDay(DateTime(2026, 12, 23, 23, 59));
    final tomorrow = verseOfDay(DateTime(2026, 12, 24));
    final month = {
      for (var d = 0; d < 30; d++) verseOfDay(DateTime(2026, 12, 1 + d)),
    };

    // Assert
    expect(night, morning);
    expect(tomorrow, isNot(morning));
    expect(month, hasLength(30));
    for (final v in month) {
      expect(v.verse, lessThanOrEqualTo(verseCount(v.surah)));
    }
  });

  test('a verse number and a pause mark never start a line', () {
    // Arrange
    final breaksBeforeMark = RegExp(' [\u06D6-\u06E9]');

    // Act
    final (text, number) = verseWithNumber(2, 255);
    final sajdah = verseWithNumber(7, 206).$1;

    // Assert
    expect(verse(2, 255), matches(breaksBeforeMark));
    expect(text, isNot(matches(breaksBeforeMark)));
    expect(text.replaceAll('\u00A0', ' ').trim(), verse(2, 255));
    expect(text, endsWith('\u00A0'));
    expect(number, '﴿٢٥٥﴾');
    expect(sajdah, endsWith('\u00A0\u06E9\u00A0'));
  });

  test('verse numbers are written in Arabic digits', () {
    // Arrange
    const number = 286;

    // Act
    final text = arabicDigits(number);

    // Assert
    expect(text, '٢٨٦');
  });
}
