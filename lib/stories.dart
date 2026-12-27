import 'mushaf.dart';

/// Where the Quran tells of a prophet.
typedef Story = ({String prophet, List<Part> passages});

/// What the book says, or a verse it quotes.
typedef Piece = ({String text, int? surah, int? verse});
typedef Chapter = ({String title, List<List<Piece>> paragraphs});

/// Lines of text under `# title` lines. A quote is `{surah:verse|text}`, with
/// a `*` before each verse that follows the first.
List<Chapter> parseStory(String text) {
  final chapters = <Chapter>[];
  for (final line in text.split('\n')) {
    if (line.startsWith('# ')) {
      chapters.add((title: line.substring(2), paragraphs: []));
    } else if (line.isNotEmpty) {
      chapters.last.paragraphs.add(_pieces(line));
    }
  }
  return chapters;
}

List<Piece> _pieces(String line) {
  final pieces = <Piece>[];
  void say(String text) {
    if (text.isNotEmpty) pieces.add((text: text, surah: null, verse: null));
  }

  var end = 0;
  for (final m in RegExp(r'\{(\d+):(\d+)\|([^}]*)\}').allMatches(line)) {
    say(line.substring(end, m.start));
    for (final (i, text) in m[3]!.split(' * ').indexed) {
      pieces.add((
        text: text,
        surah: int.parse(m[1]!),
        verse: int.parse(m[2]!) + i,
      ));
    }
    end = m.end;
  }
  say(line.substring(end));
  return pieces;
}

/// In the order the prophets came. What Ibn Kathir tells of each is in
/// `assets/stories`, under its place in this list.
const stories = <Story>[
  (
    prophet: 'آدم',
    passages: [
      (surah: 2, from: 30, to: 39),
      (surah: 7, from: 11, to: 25),
      (surah: 15, from: 26, to: 43),
      (surah: 17, from: 61, to: 65),
      (surah: 18, from: 50, to: 50),
      (surah: 20, from: 115, to: 123),
      (surah: 38, from: 71, to: 85),
    ],
  ),
  (
    prophet: 'إدريس',
    passages: [(surah: 19, from: 56, to: 57), (surah: 21, from: 85, to: 86)],
  ),
  (
    prophet: 'نوح',
    passages: [
      (surah: 7, from: 59, to: 64),
      (surah: 10, from: 71, to: 73),
      (surah: 11, from: 25, to: 49),
      (surah: 23, from: 23, to: 30),
      (surah: 26, from: 105, to: 122),
      (surah: 29, from: 14, to: 15),
      (surah: 37, from: 75, to: 82),
      (surah: 54, from: 9, to: 16),
      (surah: 71, from: 1, to: 28),
    ],
  ),
  (
    prophet: 'هود',
    passages: [
      (surah: 7, from: 65, to: 72),
      (surah: 11, from: 50, to: 60),
      (surah: 26, from: 123, to: 140),
      (surah: 41, from: 15, to: 16),
      (surah: 46, from: 21, to: 26),
      (surah: 54, from: 18, to: 21),
      (surah: 69, from: 6, to: 8),
    ],
  ),
  (
    prophet: 'صالح',
    passages: [
      (surah: 7, from: 73, to: 79),
      (surah: 11, from: 61, to: 68),
      (surah: 15, from: 80, to: 84),
      (surah: 26, from: 141, to: 159),
      (surah: 27, from: 45, to: 53),
      (surah: 54, from: 23, to: 31),
      (surah: 91, from: 11, to: 15),
    ],
  ),
  (
    prophet: 'إبراهيم',
    passages: [
      (surah: 2, from: 124, to: 132),
      (surah: 2, from: 258, to: 258),
      (surah: 2, from: 260, to: 260),
      (surah: 6, from: 74, to: 83),
      (surah: 11, from: 69, to: 76),
      (surah: 14, from: 35, to: 41),
      (surah: 15, from: 51, to: 60),
      (surah: 19, from: 41, to: 50),
      (surah: 21, from: 51, to: 73),
      (surah: 26, from: 69, to: 89),
      (surah: 29, from: 16, to: 27),
      (surah: 37, from: 83, to: 113),
      (surah: 51, from: 24, to: 34),
    ],
  ),
  (
    prophet: 'لوط',
    passages: [
      (surah: 7, from: 80, to: 84),
      (surah: 11, from: 77, to: 83),
      (surah: 15, from: 61, to: 77),
      (surah: 26, from: 160, to: 175),
      (surah: 27, from: 54, to: 58),
      (surah: 29, from: 28, to: 35),
      (surah: 54, from: 33, to: 39),
    ],
  ),
  (
    prophet: 'إسماعيل',
    passages: [
      (surah: 2, from: 125, to: 129),
      (surah: 19, from: 54, to: 55),
      (surah: 37, from: 100, to: 111),
    ],
  ),
  (
    prophet: 'إسحاق ويعقوب',
    passages: [
      (surah: 2, from: 132, to: 133),
      (surah: 11, from: 71, to: 73),
      (surah: 21, from: 72, to: 73),
      (surah: 37, from: 112, to: 113),
      (surah: 38, from: 45, to: 47),
    ],
  ),
  (prophet: 'يوسف', passages: [(surah: 12, from: 4, to: 101)]),
  (
    prophet: 'شعيب',
    passages: [
      (surah: 7, from: 85, to: 93),
      (surah: 11, from: 84, to: 95),
      (surah: 26, from: 176, to: 191),
      (surah: 29, from: 36, to: 37),
    ],
  ),
  (
    prophet: 'أيوب',
    passages: [(surah: 21, from: 83, to: 84), (surah: 38, from: 41, to: 44)],
  ),
  (
    prophet: 'ذو الكفل',
    passages: [(surah: 21, from: 85, to: 86), (surah: 38, from: 48, to: 48)],
  ),
  (
    prophet: 'موسى وهارون',
    passages: [
      (surah: 2, from: 49, to: 61),
      (surah: 2, from: 67, to: 73),
      (surah: 5, from: 20, to: 26),
      (surah: 7, from: 103, to: 156),
      (surah: 10, from: 75, to: 92),
      (surah: 18, from: 60, to: 82),
      (surah: 20, from: 9, to: 98),
      (surah: 26, from: 10, to: 68),
      (surah: 27, from: 7, to: 14),
      (surah: 28, from: 3, to: 46),
      (surah: 40, from: 23, to: 46),
      (surah: 43, from: 46, to: 56),
      (surah: 44, from: 17, to: 33),
      (surah: 79, from: 15, to: 26),
    ],
  ),
  (
    prophet: 'داود',
    passages: [
      (surah: 2, from: 246, to: 251),
      (surah: 21, from: 78, to: 80),
      (surah: 34, from: 10, to: 11),
      (surah: 38, from: 17, to: 26),
    ],
  ),
  (
    prophet: 'سليمان',
    passages: [
      (surah: 21, from: 78, to: 82),
      (surah: 27, from: 15, to: 44),
      (surah: 34, from: 12, to: 14),
      (surah: 38, from: 30, to: 40),
    ],
  ),
  (prophet: 'إلياس', passages: [(surah: 37, from: 123, to: 132)]),
  (
    prophet: 'اليسع',
    passages: [(surah: 6, from: 86, to: 86), (surah: 38, from: 48, to: 48)],
  ),
  (
    prophet: 'يونس',
    passages: [
      (surah: 10, from: 98, to: 98),
      (surah: 21, from: 87, to: 88),
      (surah: 37, from: 139, to: 148),
      (surah: 68, from: 48, to: 50),
    ],
  ),
  (
    prophet: 'زكريا ويحيى',
    passages: [
      (surah: 3, from: 37, to: 41),
      (surah: 19, from: 2, to: 15),
      (surah: 21, from: 89, to: 90),
    ],
  ),
  (
    prophet: 'عيسى ومريم',
    passages: [
      (surah: 3, from: 35, to: 37),
      (surah: 3, from: 42, to: 59),
      (surah: 4, from: 156, to: 159),
      (surah: 5, from: 110, to: 118),
      (surah: 19, from: 16, to: 36),
      (surah: 43, from: 57, to: 64),
      (surah: 61, from: 6, to: 6),
    ],
  ),
  (
    prophet: 'محمد ﷺ',
    passages: [
      (surah: 9, from: 40, to: 40),
      (surah: 17, from: 1, to: 1),
      (surah: 33, from: 40, to: 40),
      (surah: 33, from: 45, to: 48),
      (surah: 48, from: 29, to: 29),
      (surah: 53, from: 1, to: 18),
      (surah: 93, from: 1, to: 11),
      (surah: 94, from: 1, to: 8),
      (surah: 96, from: 1, to: 5),
    ],
  ),
];
