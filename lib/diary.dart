import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'adhkar.dart';
import 'mushaf.dart';
import 'prayers.dart';

typedef Entry = ({String value, int at});

const _account = 'set.account';

/// About the phone, whoever is signed in on it.
const _ofPhone = {
  'set.start',
  'set.last',
  'set.open',
  'set.stats',
  'set.welcomed',
};

/// Never leaves the phone.
const _private = {..._ofPhone, _account, 'set.cloudAt'};

enum Mark { none, onTime, late }

/// Everything the user did or chose, as one flat map where the newest write of
/// a key wins. That makes syncing two devices a plain merge.
class Diary extends ChangeNotifier {
  Diary(this._file, {int Function()? clock})
    : _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch) {
    reload();
    if (this['set.start'] == null) put('set.start', '${_clock()}');
  }

  final File? _file;
  final int Function() _clock;
  final _entries = <String, Entry>{};

  String? operator [](String key) => _entries[key]?.value;

  // shortcut: two isolates writing in the same millisecond can lose one write, move to sqlite if it ever shows.
  void put(String key, String value) {
    _refresh();
    final last = _entries[key]?.at ?? 0;
    _entries[key] = (value: value, at: max(_clock(), last + 1));
    _save();
    notifyListeners();
  }

  /// Picks up what another isolate of the app wrote.
  void reload() {
    if (_refresh()) notifyListeners();
  }

  bool _refresh() {
    final file = _readFile();
    final (mine, theirs) = (_owner(_entries), _owner(file));
    // Another isolate handed the phone over: nothing of the old account may
    // end up in the new one.
    final handedOver = mine != null && theirs != null && mine != theirs;
    if (handedOver) _entries.clear();
    return _mergeIn(file) || handedOver;
  }

  static String? _owner(Map<String, Entry> entries) {
    final id = entries[_account]?.value ?? '';
    return id.isEmpty ? null : id;
  }

  /// Makes this the diary of [account]. The first account takes over what was
  /// written without one; after that everyone finds only their own.
  void switchTo(String account) {
    _refresh();
    final before = _owner(_entries);
    if (before == account) return;
    final at = _entries[_account]?.at ?? 0;
    if (before != null) {
      _save(before);
      final phone = {for (final key in _ofPhone) key: ?_entries[key]};
      _entries
        ..clear()
        ..addAll(_readFile(account))
        ..addAll(phone);
    }
    _entries[_account] = (value: account, at: max(_clock(), at + 1));
    _save();
    notifyListeners();
  }

  /// The next account to sign in takes over what is here.
  void leaveAccount() => put(_account, '');

  static bool _shared(String key, bool settings) =>
      settings ? !_private.contains(key) : !key.startsWith('set.');

  /// For another device of the user, [settings] only for their account.
  String exportShared({bool settings = false}) => _encode({
    for (final e in _entries.entries)
      if (_shared(e.key, settings)) e.key: e.value,
  });

  bool importShared(String json, {bool settings = false}) {
    final remote = _decode(json)..removeWhere((k, _) => !_shared(k, settings));
    _refresh();
    final changed = _mergeIn(remote);
    if (changed) {
      _save();
      notifyListeners();
    }
    return changed;
  }

  bool _mergeIn(Map<String, Entry> other) {
    var changed = false;
    other.forEach((key, e) {
      if (e.at > (_entries[key]?.at ?? -1)) {
        _entries[key] = e;
        changed = true;
      }
    });
    return changed;
  }

  /// The diary in use, or the one [account] left behind.
  File? _fileOf(String? account) => account == null || _file == null
      ? _file
      : File('${_file.parent.path}/diary.$account.json');

  Map<String, Entry> _readFile([String? account]) {
    final file = _fileOf(account);
    if (file == null || !file.existsSync()) return {};
    final raw = file.readAsStringSync();
    try {
      return _decode(raw);
    } on FormatException {
      file.copySync('${file.path}.bad');
      return {};
    }
  }

  void _save([String? account]) {
    final file = _fileOf(account);
    if (file == null) return;
    file.parent.createSync(recursive: true);
    File('${file.path}.$hashCode.tmp')
      ..writeAsStringSync(_encode(_entries), flush: true)
      ..renameSync(file.path);
  }

  static String _encode(Map<String, Entry> entries) =>
      jsonEncode(entries.map((k, e) => MapEntry(k, [e.value, e.at])));

  static Map<String, Entry> _decode(String raw) {
    if (jsonDecode(raw) case final Map<String, dynamic> map) {
      return map.map(
        (k, v) => switch (v) {
          [final String value, final int at] => MapEntry(k, (
            value: value,
            at: at,
          )),
          _ => throw FormatException('Bad entry', k),
        },
      );
    }
    throw const FormatException('Not a diary');
  }

  // --- prayers
  static String _prayerKey(Slot s) => 'prayed.${s.day}.${s.prayer.name}';

  Mark mark(Slot s) =>
      Mark.values.asNameMap()[this[_prayerKey(s)]] ?? Mark.none;

  void setPrayed(Slot s, DateTime now) =>
      put(_prayerKey(s), (now.isBefore(s.end) ? Mark.onTime : Mark.late).name);

  void clearPrayed(Slot s) => put(_prayerKey(s), Mark.none.name);

  /// Prayers from before the app was installed are not counted against anyone.
  bool counts(Slot s, DateTime now) =>
      !s.at.isAfter(now) && s.end.millisecondsSinceEpoch > _int('set.start', 0);

  static String _sunnahKey(Slot s, Sunnah sunnah) =>
      'sunnah.${s.day}.${sunnah.name}';

  bool sunnahDone(Slot s, Sunnah sunnah) => this[_sunnahKey(s, sunnah)] == '1';
  void setSunnah(Slot s, Sunnah sunnah, {required bool done}) =>
      put(_sunnahKey(s, sunnah), done ? '1' : '0');

  // --- worship
  bool adhkarDone(String day, Period p) => this['adhkar.$day.${p.name}'] == '1';
  void setAdhkarDone(String day, Period p) => put('adhkar.$day.${p.name}', '1');
  bool kahfDone(String day) => this['kahf.$day'] == '1';
  void setKahfDone(String day) => put('kahf.$day', '1');
  int pages(String day) => _int('quran.$day', 0);
  void setPages(String day, int pages) => put('quran.$day', '${max(0, pages)}');

  // --- settings
  City get city => cities.firstWhere(
    (c) => c.name == this['set.city'],
    orElse: () => cities.first,
  );
  int get preMinutes => _int('set.pre', 10);

  /// The page to read next. Finishing the last one starts a new khatma.
  int get mushafPage => _int('mushaf.page', 1).clamp(1, mushafPages);
  void setMushafPage(int page) => put('mushaf.page', '$page');
  int get khatmas => _int('khatmas', 0);
  void addKhatma() => put('khatmas', '${khatmas + 1}');

  int tasbih(String day) => _int('tasbih.$day', 0);
  void setTasbih(String day, int count) => put('tasbih.$day', '$count');

  int get hijriShift => _int('set.hijri', 0);
  PrayerClock get clock => PrayerClock(city, hijriShift: hijriShift);
  int get zikrMinutes => _int('set.zikr', 20);
  int get targetPages => _int('set.pages', 2);
  bool get sound => this['set.sound'] != '0';
  bool get adhan => this['set.adhan'] != '0';
  bool get adhanOnSilent => this['set.adhanSilent'] != '0';

  /// Whether the adhan is heard on a phone that [isBusy], or even [inCall].
  bool playsAdhan({required bool isBusy, required bool inCall}) =>
      sound && adhan && !(adhanOnSilent ? inCall : isBusy);
  bool get fasting => this['set.fast'] != '0';
  bool get qiyam => this['set.qiyam'] == '1';
  bool get stats => this['set.stats'] != '0';

  int _int(String key, int fallback) =>
      int.tryParse(this[key] ?? '') ?? fallback;
}
