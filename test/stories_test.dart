import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/mushaf.dart';
import 'package:zikray/stories.dart';

void main() {
  List<Chapter> story(int i) =>
      parseStory(File('assets/stories/$i.txt').readAsStringSync());

  test('a story comes in chapters, each verse with its place', () {
    // Arrange
    const text =
        '# الأول\nقال تعالى: {112:1|قُلْ هُوَ * اللَّهُ الصَّمَدُ} انتهى.\n'
        'فقرة تانية\n# الثاني\n{1:2|الْحَمْدُ}\n';

    // Act
    final [first, second] = parseStory(text);

    // Assert
    expect(first.title, 'الأول');
    expect(first.paragraphs, [
      [
        (text: 'قال تعالى: ', surah: null, verse: null),
        (text: 'قُلْ هُوَ', surah: 112, verse: 1),
        (text: 'اللَّهُ الصَّمَدُ', surah: 112, verse: 2),
        (text: ' انتهى.', surah: null, verse: null),
      ],
      [(text: 'فقرة تانية', surah: null, verse: null)],
    ]);
    expect(second.title, 'الثاني');
    expect(second.paragraphs, [
      [(text: 'الْحَمْدُ', surah: 1, verse: 2)],
    ]);
  });

  test('a story that is not there has no chapters', () {
    // Act
    final chapters = parseStory('');

    // Assert
    expect(chapters, isEmpty);
  });

  test('every verse in the stories reads as in the mushaf', () {
    // Arrange
    final quotes = [
      for (var i = 0; i < stories.length; i++)
        for (final c in story(i))
          for (final p in c.paragraphs) ...p.where((p) => p.surah != null),
    ];

    // Act
    final wrong = quotes.where(
      (q) =>
          q.text.isEmpty ||
          q.verse! > verseCount(q.surah!) ||
          !' ${verse(q.surah!, q.verse!)} '.contains(' ${q.text} '),
    );

    // Assert
    expect(quotes.length, greaterThan(3000));
    expect(wrong, isEmpty);
  });

  test('every prophet has a story that names them and is clean text', () {
    // Arrange
    final names = [
      for (final s in stories)
        s.prophet.split(' ').firstWhere((w) => w != 'ذو').replaceAll('ﷺ', ''),
    ];

    for (final (i, name) in names.indexed) {
      // Act
      final chapters = story(i);
      final said = [
        for (final c in chapters) ...[
          c.title,
          for (final p in c.paragraphs)
            for (final piece in p)
              if (piece.surah == null) piece.text,
        ],
      ].join('\n');

      // Assert
      expect(said, contains(name));
      expect(chapters.where((c) => c.paragraphs.isEmpty), isEmpty);
      expect(said, isNot(contains(RegExp(r'[{}\[\]<>|=]|http|&\w+;'))));
    }
  });
}
