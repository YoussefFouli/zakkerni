import 'package:quran/quran.dart' as q;

const mushafPages = 604;
const surahCount = 114;
final basmala = q.getVerse(1, 1);

/// A run of verses from one surah on one page of the Madinah mushaf.
typedef Part = ({int surah, int from, int to});

String surahName(int surah) => q.getSurahNameArabic(surah);
int verseCount(int surah) => q.getVerseCount(surah);
bool isMakki(int surah) => q.getPlaceOfRevelation(surah) == 'Makkah';
int pageOf(int surah, int verse) => q.getPageNumber(surah, verse);

/// The source puts the basmala inside the first verse of every surah. It is a
/// verse of its own only in al-Fatiha, elsewhere the page draws it as a header.
String verse(int surah, int number) {
  final text = q.getVerse(surah, number);
  if (number != 1 || surah == 1 || surah == 9) return text;
  return text.split(' ').skip(4).join(' ');
}

bool opensWithBasmala(int surah) => surah != 1 && surah != 9;

List<Part> partsOf(int page) => [
  for (final Map p in q.getPageData(page))
    (surah: p['surah'] as int, from: p['start'] as int, to: p['end'] as int),
];

int juzOf(int page) {
  final first = partsOf(page).first;
  return q.getJuzNumber(first.surah, first.from);
}

/// A verse with its number, kept from starting a line with the number or with
/// a pause mark, as the print does.
(String, String) verseWithNumber(int surah, int number) => (
  '${verse(surah, number).replaceAll(RegExp(' (?=[\u06D6-\u06E9])'), '\u00A0')}\u00A0',
  '\uFD3F${arabicDigits(number)}\uFD3E',
);

String arabicDigits(int n) => '$n'.replaceAllMapped(
  RegExp(r'\d'),
  (m) => String.fromCharCode(0x660 + int.parse(m[0]!)),
);

/// Without vowel signs and spelling variants, for searching.
String plainArabic(String s) => s
    .replaceAll(RegExp('[ً-ٰٟـ]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .trim();

/// Whether [query] is in [text], however its hamzas are typed.
bool hasWords(String text, String query) =>
    plainArabic(text).contains(plainArabic(query));

/// Surahs whose name has [query].
List<int> findSurahs(String query) => [
  for (var s = 1; s <= surahCount; s++)
    if (hasWords(surahName(s), query)) s,
];

/// Short verses that read well on their own.
const _daily = [
  (94, 6),
  (13, 28),
  (2, 152),
  (2, 153),
  (3, 139),
  (39, 53),
  (40, 60),
  (2, 186),
  (29, 69),
  (16, 97),
  (93, 5),
  (20, 114),
  (9, 51),
  (21, 87),
  (33, 41),
  (47, 7),
  (55, 60),
  (14, 7),
  (65, 3),
  (3, 200),
  (16, 128),
  (50, 16),
  (57, 4),
  (17, 9),
  (25, 74),
  (3, 8),
  (2, 201),
  (59, 18),
  (99, 7),
  (103, 3),
];

({int surah, int verse}) verseOfDay(DateTime day) {
  final n = DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(2026));
  final (surah, verse) = _daily[n.inDays % _daily.length];
  return (surah: surah, verse: verse);
}
