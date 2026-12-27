import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/reciters.dart';

void main() {
  late Uri asked;
  QuranAudio answering(Object body) => QuranAudio((url) async {
    asked = url;
    return body is String ? body : jsonEncode(body);
  });

  Map<String, Object> mushaf(int id, String surahs, {String? server}) => {
    'id': id,
    'name': ' حفص ',
    'server': server ?? 'https://cdn.example/$id/',
    'surah_list': surahs,
  };
  final all = [for (var s = 1; s <= 114; s++) s].join(',');

  test('reciters with the whole mushaf come before the others', () async {
    // Arrange
    final source = answering({
      'reciters': [
        {
          'name': 'الأول ',
          'moshaf': [mushaf(1, '1,2'), mushaf(2, all)],
        },
        {
          'name': 'التاني',
          'moshaf': [mushaf(3, all)],
        },
      ],
    });

    // Act
    final found = await source.moreReciters();

    // Assert
    expect(asked.toString(), contains('/reciters?language=ar'));
    expect(found.map((r) => r.id), ['m2', 'm3', 'm1']);
    expect(found.first.label, 'الأول، حفص');
    expect(found.last.surahs, [1, 2]);
    expect((found.last.has(2), found.last.has(3)), (true, false));
  });

  test('a reciter without a secure address is refused', () {
    // Arrange
    final source = answering({
      'reciters': [
        {
          'name': 'x',
          'moshaf': [mushaf(1, all, server: 'http://cdn.example/')],
        },
      ],
    });

    // Act
    final found = source.moreReciters();

    // Assert
    expect(found, throwsFormatException);
  });

  test('stations keep their name and address', () async {
    // Arrange
    final source = answering({
      'radios': [
        {'name': ' إذاعة ', 'url': 'https://radio.example/1'},
      ],
    });

    // Act
    final found = await source.stations();

    // Assert
    expect(asked.toString(), contains('radios?language=ar'));
    expect(found, [(name: 'إذاعة', url: 'https://radio.example/1')]);
  });

  test('files of mp3quran.net are numbered with three digits', () async {
    // Arrange
    const reciter = Reciter(
      'm1',
      'x',
      server: 'https://cdn.example/',
      surahs: [2, 36, 114],
    );

    // Act
    final files = await answering('').files(reciter);

    // Assert
    expect(files, {
      2: 'https://cdn.example/002.mp3',
      36: 'https://cdn.example/036.mp3',
      114: 'https://cdn.example/114.mp3',
    });
  });

  test('files of quran.com come in the order of the mushaf', () async {
    // Arrange
    final source = answering({
      'audio_files': [
        {'chapter_id': 3, 'audio_url': 'https://a.example/3.mp3'},
        {'chapter_id': 1, 'audio_url': 'https://a.example/1.mp3'},
      ],
    });

    // Act
    final files = await source.files(const Reciter('7', 'x'));

    // Assert
    expect(asked.path, endsWith('/chapter_recitations/7'));
    expect(files.entries.map((f) => (f.key, f.value)), [
      (1, 'https://a.example/1.mp3'),
      (3, 'https://a.example/3.mp3'),
    ]);
  });

  test(
    'verse times are read, and not asked for where there are none',
    () async {
      // Arrange
      final source = answering({
        'audio_file': {
          'timestamps': [
            {'verse_key': '112:1', 'timestamp_from': 0, 'timestamp_to': 1500.4},
            {
              'verse_key': '112:2',
              'timestamp_from': 1500,
              'timestamp_to': 3000,
            },
          ],
        },
      });

      // Act
      final times = await source.verseTimes(const Reciter('7', 'x'), 112);
      final none = await QuranAudio(
        (_) => throw StateError('asked'),
      ).verseTimes(const Reciter('m1', 'x', server: 'https://a/'), 112);

      // Assert
      expect(asked.toString(), endsWith('/7/112?segments=true'));
      expect(times, [
        (verse: 1, from: Duration.zero, to: const Duration(milliseconds: 1500)),
        (
          verse: 2,
          from: const Duration(milliseconds: 1500),
          to: const Duration(milliseconds: 3000),
        ),
      ]);
      expect(none, isEmpty);
    },
  );

  test('the tafsir comes as plain text', () async {
    // Arrange
    final source = answering({
      'tafsir': {'text': '<p>قل -أيها <b>الرسول</b>-</p>\n'},
    });

    // Act
    final text = await source.tafsir(112, 1);

    // Assert
    expect(asked.path, endsWith('/tafsirs/16/by_ayah/112:1'));
    expect(text, 'قل -أيها الرسول-');
  });

  /// Every page of a surah's tafsir, as the first verse of each explanation.
  (QuranAudio, List<String>) tafsirPages(List<List<int>> pages) {
    final asked = <String>[];
    return (
      QuranAudio((url) async {
        asked.add('${url.path.split('/v4').last}?${url.query}');
        final page = int.parse(url.queryParameters['page']!);
        return jsonEncode({
          'tafsirs': [
            for (final v in pages[page - 1])
              {'verse_key': '7:$v', 'text': '<p>معنى $v</p>'},
            {'verse_key': '7:${pages[page - 1].last}', 'text': ' '},
          ],
          'pagination': {'next_page': page < pages.length ? page + 1 : null},
        });
      }),
      asked,
    );
  }

  test('verses that are explained together come together', () async {
    // Arrange
    final (source, asked) = tafsirPages([
      [1, 5, 9],
      [10, 12, 15],
      [16],
    ]);

    // Act
    final tafsir = await source.tafsirOf((surah: 7, from: 7, to: 13));

    // Assert
    expect(tafsir, [
      (verses: (surah: 7, from: 7, to: 8), text: 'معنى 5'),
      (verses: (surah: 7, from: 9, to: 9), text: 'معنى 9'),
      (verses: (surah: 7, from: 10, to: 11), text: 'معنى 10'),
      (verses: (surah: 7, from: 12, to: 13), text: 'معنى 12'),
    ]);
    expect(asked, [
      '/tafsirs/16/by_chapter/7?per_page=50&page=1',
      '/tafsirs/16/by_chapter/7?per_page=50&page=2',
    ]);
  });

  test('a passage that ends a page does not ask for the next one', () async {
    // Arrange
    final (source, asked) = tafsirPages([
      [1, 5],
      [6],
    ]);

    // Act
    final tafsir = await source.tafsirOf((surah: 7, from: 5, to: 5));

    // Assert
    expect(tafsir, [(verses: (surah: 7, from: 5, to: 5), text: 'معنى 5')]);
    expect(asked, hasLength(1));
  });

  test('verses without a tafsir are still there to be read', () async {
    // Arrange
    final (source, asked) = tafsirPages([
      [9],
      [10],
    ]);

    // Act
    final tafsir = await source.tafsirOf((surah: 7, from: 7, to: 12));

    // Assert
    expect(tafsir, [
      (verses: (surah: 7, from: 7, to: 8), text: ''),
      (verses: (surah: 7, from: 9, to: 9), text: 'معنى 9'),
      (verses: (surah: 7, from: 10, to: 12), text: 'معنى 10'),
    ]);
    expect(asked, hasLength(2));
  });

  test('a passage without internet says so', () {
    // Arrange
    final source = QuranAudio(
      (_) async => throw const SocketException('offline'),
    );

    // Act
    final texts = source.tafsirOf((surah: 7, from: 59, to: 64));

    // Assert
    expect(
      texts,
      throwsA(
        isA<SocketException>().having((e) => e.message, 'message', 'offline'),
      ),
    );
  });

  test('an answer that is not an object is refused', () {
    // Arrange
    final source = answering('[]');

    // Act
    final text = source.tafsir(112, 1);

    // Assert
    expect(text, throwsFormatException);
  });

  test('a chosen reciter survives being saved', () {
    // Arrange
    const reciter = Reciter(
      'm5',
      'أحمد',
      style: 'ورش',
      server: 'https://cdn.example/',
      surahs: [1, 2],
    );

    // Act
    final json = jsonDecode(jsonEncode(reciter.toJson()));
    final back = Reciter.fromJson(json as Map<String, dynamic>);

    // Assert
    expect(back.toJson(), reciter.toJson());
    expect(
      (back.hasVerseTimes, back.has(1), back.has(3)),
      (false, true, false),
    );
    expect(quranComReciters.first.hasVerseTimes, isTrue);
    expect(quranComReciters.first.label, 'مشاري راشد العفاسي');
  });
}
