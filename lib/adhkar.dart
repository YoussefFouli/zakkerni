import 'package:flutter/services.dart';

import 'prayers.dart';

enum Period {
  morning('الصباح'),
  evening('المساء'),
  after('بعد الصلاة'),
  sleep('النوم'),

  /// Tasbih, istighfar and salawat, whose wording fits any time of day.
  anytime('في أي وقت');

  const Period(this.label);
  final String label;
}

class Zikr {
  const Zikr(this.id, this.count, this.text);
  final int id;
  final int count;
  final String text;

  /// Quran is shown, never read out by a synthetic voice.
  bool get isQuran => text.contains('﴿');
}

typedef Adhkar = Map<Period, List<Zikr>>;

/// Lines of `id|count|text`, ids as in hisnmuslim.com.
List<Zikr> parseAdhkar(String raw) => [
  for (final line in raw.split('\n'))
    if (line.trim().isNotEmpty)
      switch (line.trim().split('|')) {
        [final id, final count, final text] => Zikr(
          int.parse(id),
          int.parse(count),
          text,
        ),
        _ => throw FormatException('Bad zikr line', line),
      },
];

typedef DuaGroup = ({String title, List<Zikr> duas});

/// The same lines, under `# title` headers.
List<DuaGroup> parseDuas(String raw) => [
  for (final group in raw.split(RegExp('^# ', multiLine: true)).skip(1))
    (
      title: group.split('\n').first.trim(),
      duas: parseAdhkar(group.split('\n').skip(1).join('\n')),
    ),
];

Future<Adhkar> loadAdhkar(AssetBundle bundle) async => {
  for (final p in Period.values)
    p: parseAdhkar(await bundle.loadString('assets/adhkar/${p.name}.txt')),
};

List<Zikr> afterPrayer(Adhkar adhkar, Prayer prayer) => [
  for (final z in adhkar[Period.after]!)
    if (switch (z.id) {
      72 => prayer == Prayer.fajr || prayer == Prayer.maghrib,
      73 => prayer == Prayer.fajr,
      _ => true,
    })
      z,
];
