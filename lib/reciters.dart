import 'dart:convert';
import 'dart:math';

import 'mushaf.dart';
import 'online.dart';

/// A recitation of the mushaf that streams from the internet.
class Reciter {
  const Reciter(
    this.id,
    this.name, {
    this.style = '',
    this.server,
    this.surahs,
  });

  Reciter.fromJson(Map<String, dynamic> json)
    : this(
        json['id'] as String,
        json['name'] as String,
        style: json['style'] as String,
        server: json['server'] as String?,
        surahs: (json['surahs'] as List?)?.cast<int>(),
      );

  final String id;
  final String name;
  final String style;

  /// Folder of the files on mp3quran.net. Null for those of quran.com, which
  /// also tell when each verse starts.
  final String? server;

  /// Null means all of them.
  final List<int>? surahs;

  bool get hasVerseTimes => server == null;
  bool has(int surah) => surahs?.contains(surah) ?? true;
  String get label => style.isEmpty ? name : '$name، $style';

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'style': style,
    'server': server,
    'surahs': surahs,
  };
}

/// Complete recitations of quran.com, ids as there.
const quranComReciters = [
  Reciter('7', 'مشاري راشد العفاسي'),
  Reciter('6', 'محمود خليل الحصري'),
  Reciter('9', 'محمد صديق المنشاوي', style: 'مرتل'),
  Reciter('2', 'عبد الباسط عبد الصمد', style: 'مرتل'),
  Reciter('1', 'عبد الباسط عبد الصمد', style: 'مجود'),
  Reciter('3', 'عبد الرحمن السديس'),
  Reciter('10', 'سعود الشريم'),
  Reciter('97', 'ياسر الدوسري'),
  Reciter('4', 'أبو بكر الشاطري'),
  Reciter('5', 'هاني الرفاعي'),
  Reciter('161', 'خليفة الطنيجي'),
];

typedef Station = ({String name, String url});

/// When a verse is recited, in the file of its surah.
typedef VerseTime = ({int verse, Duration from, Duration to});

/// Verses with what they mean.
typedef Explained = ({Part verses, String text});

/// Reads what quran.com and mp3quran.net offer.
class QuranAudio {
  QuranAudio([this._fetch = download]);
  final Fetch _fetch;

  static const _quranCom = 'https://api.quran.com/api/v4';
  static const _mp3quran = 'https://mp3quran.net/api/v3';

  Future<Map<String, dynamic>> _json(String url) async {
    if (jsonDecode(await _fetch(Uri.parse(url)))
        case final Map<String, dynamic> map) {
      return map;
    }
    throw FormatException('Not an object', url);
  }

  /// The many reciters of mp3quran.net, those with the most surahs first.
  Future<List<Reciter>> moreReciters() async {
    final json = await _json('$_mp3quran/reciters?language=ar');
    final all = [
      for (final r in json['reciters'] as List)
        for (final m in r['moshaf'] as List)
          Reciter(
            'm${m['id']}',
            (r['name'] as String).trim(),
            style: (m['name'] as String).trim(),
            server: _secure(m['server'] as String),
            surahs: [
              for (final s in (m['surah_list'] as String).split(','))
                int.parse(s),
            ],
          ),
    ];
    return [
      for (final r in all)
        if (r.surahs!.length == surahCount) r,
      for (final r in all)
        if (r.surahs!.length != surahCount) r,
    ];
  }

  Future<List<Station>> stations() async {
    final json = await _json('$_mp3quran/radios?language=ar');
    return [
      for (final s in json['radios'] as List)
        (name: (s['name'] as String).trim(), url: _secure(s['url'] as String)),
    ];
  }

  /// Where the files of [reciter] are, by surah.
  Future<Map<int, String>> files(Reciter reciter) async {
    if (reciter.server case final server?) {
      return {
        for (var s = 1; s <= surahCount; s++)
          if (reciter.has(s)) s: '$server${'$s'.padLeft(3, '0')}.mp3',
      };
    }
    final json = await _json('$_quranCom/chapter_recitations/${reciter.id}');
    final found = {
      for (final f in json['audio_files'] as List)
        f['chapter_id'] as int: _secure(f['audio_url'] as String),
    };
    return {for (var s = 1; s <= surahCount; s++) s: ?found[s]};
  }

  Future<List<VerseTime>> verseTimes(Reciter reciter, int surah) async {
    if (!reciter.hasVerseTimes) return const [];
    final json = await _json(
      '$_quranCom/chapter_recitations/${reciter.id}/$surah?segments=true',
    );
    return [
      for (final t in json['audio_file']['timestamps'] as List)
        (
          verse: int.parse((t['verse_key'] as String).split(':').last),
          from: Duration(milliseconds: (t['timestamp_from'] as num).round()),
          to: Duration(milliseconds: (t['timestamp_to'] as num).round()),
        ),
    ];
  }

  /// Al-Tafsir al-Muyassar, by the King Fahd Quran Complex.
  Future<String> tafsir(int surah, int verse) async {
    final json = await _json('$_quranCom/tafsirs/16/by_ayah/$surah:$verse');
    return _plain(json['tafsir']['text'] as String);
  }

  /// The same for the verses of [part], some of which are explained together.
  Future<List<Explained>> tafsirOf(Part part) async {
    final texts = {part.from: ''};
    var last = 0;
    // The pages count explanations, so where a verse is cannot be reckoned.
    for (int? page = 1; page != null && last < part.to;) {
      final json = await _json(
        '$_quranCom/tafsirs/16/by_chapter/${part.surah}?per_page=50&page=$page',
      );
      for (final t in json['tafsirs'] as List) {
        last = int.parse((t['verse_key'] as String).split(':').last);
        final text = _plain(t['text'] as String);
        // An explanation is kept with the first of its verses.
        if (last <= part.to && text.isNotEmpty) {
          texts[max(last, part.from)] = text;
        }
      }
      page = json['pagination']['next_page'] as int?;
    }
    final starts = [...texts.keys, part.to + 1];
    return [
      for (final (i, MapEntry(key: from, value: text)) in texts.entries.indexed)
        (
          verses: (surah: part.surah, from: from, to: starts[i + 1] - 1),
          text: text,
        ),
    ];
  }

  static String _plain(String html) =>
      html.replaceAll(RegExp('<[^>]*>'), '').trim();

  static String _secure(String url) {
    final uri = Uri.parse(url);
    if (uri.scheme != 'https') throw FormatException('Not https', url);
    return url;
  }
}
