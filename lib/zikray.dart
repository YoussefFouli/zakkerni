import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

import 'adhkar.dart';
import 'companion.dart';
import 'diary.dart';
import 'mushaf.dart';
import 'prayers.dart';

/// Makes noise. [text] null means the chime alone.
abstract class Speaker {
  Future<void> say(String? text);
  Future<void> stop();
}

/// Live state behind the robot and the panel.
class Zikray extends ChangeNotifier {
  Zikray(
    this.diary,
    this.adhkar, {
    required this.speaker,
    DateTime Function()? clock,
    this.isBusy = _never,
    this.announces = true,
  }) : _clock = clock ?? DateTime.now,
       companion = Companion(diary, adhkar) {
    _look();
    diary.addListener(_onDiary);
  }

  static Future<bool> _never() async => false;

  final Diary diary;
  final Adhkar adhkar;
  final Speaker speaker;
  final Companion companion;

  /// In a call, a meeting or full screen: the robot waves and stays quiet.
  final Future<bool> Function() isBusy;

  /// On Android the alarm does the announcing, the screens only show it.
  final bool announces;
  final DateTime Function() _clock;

  late tz.TZDateTime now;
  late Moment moment;
  bool busy = false;
  String? _dismissed;
  Slot? justPrayed;
  late tz.TZDateTime _prayedAt;
  final _counts = <String, int>{};

  void _look() {
    now = companion.clock.now(_clock());
    moment = companion.momentAt(now);
  }

  void _onDiary() {
    final clock = companion.clock;
    if (clock.city != diary.city || clock.hijriShift != diary.hijriShift) {
      companion.settingsChanged();
    }
    _look();
    notifyListeners();
  }

  Future<void> tick() async {
    diary.reload();
    _look();
    busy = moment.alerts && await isBusy();
    if (justPrayed != null &&
        now.difference(_prayedAt) >= const Duration(minutes: 1)) {
      justPrayed = null;
    }
    final news = announces && companion.announce(moment);
    if (news) justPrayed = null;
    notifyListeners();
    if (news && !busy && diary.sound) await speaker.say(moment.speech);
  }

  Mood get mood => justPrayed != null ? Mood.happy : moment.mood;

  bool get bubbleOpen =>
      justPrayed != null ||
      (moment.alerts && !busy && _dismissed != moment.key);

  void dismiss() {
    justPrayed = null;
    _dismissed = moment.key;
    speaker.stop();
    notifyListeners();
  }

  void prayed(Slot slot) {
    // Making up an older prayer must not silence the one being called now.
    if (slot.at == companion.clock.current(now).at) {
      speaker.stop();
      justPrayed = slot;
      _prayedAt = now;
    }
    diary.setPrayed(slot, now);
  }

  void readKahf() {
    diary.setKahfDone(dayKey(now));
    dismiss();
  }

  /// The robot asks for these after isha only.
  void prayedSunnah(List<Sunnah> sunan) {
    final isha = companion.clock.current(now);
    for (final s in sunan) {
      diary.setSunnah(isha, s, done: true);
    }
    dismiss();
  }

  void addPages(int n) {
    // After midnight the wird still belongs to the evening before.
    final day = wirdDay;
    diary.setPages(day, diary.pages(day) + n);
  }

  /// Counts [page] in today's wird. The khatma moves only when it was its next
  /// page, so reading al-Kahf on Friday does not lose the place.
  void readPage(int page) {
    addPages(1);
    if (page != diary.mushafPage) return;
    if (page == mushafPages) diary.addKhatma();
    diary.setMushafPage(page == mushafPages ? 1 : page + 1);
  }

  /// Days to the end of the mushaf at the chosen daily pages.
  int? get khatmaDays => diary.targetPages == 0
      ? null
      : ((mushafPages + 1 - diary.mushafPage) / diary.targetPages).ceil();

  /// The daily pages that finish the mushaf in [days].
  int pagesToFinishIn(int days) =>
      ((mushafPages + 1 - diary.mushafPage) / days).ceil();

  /// The exact time, [now] only moves every few seconds.
  tz.TZDateTime get instant => companion.clock.now(_clock());

  String get wirdDay => companion.clock.current(now).day;

  Period get periodNow => switch (companion.clock.current(now).prayer) {
    Prayer.fajr || Prayer.dhuhr => Period.morning,
    Prayer.isha => Period.sleep,
    _ => Period.evening,
  };

  // --- adhkar counters, kept while the app runs
  (String, List<Zikr>) session(Period p) {
    final slot = companion.clock.current(now);
    if (p != Period.after) return ('${slot.day}.${p.name}', adhkar[p]!);
    final prayer = (justPrayed ?? slot).prayer;
    return (
      '${slot.day}.${p.name}.${prayer.name}',
      afterPrayer(adhkar, prayer),
    );
  }

  int remaining(Period p, Zikr z) =>
      _counts['${session(p).$1}.${z.id}'] ?? z.count;

  void count(Period p, Zikr z) {
    final left = remaining(p, z);
    if (left == 0) return;
    final (key, list) = session(p);
    _counts['$key.${z.id}'] = left - 1;
    if (p != Period.after && list.every((z) => remaining(p, z) == 0)) {
      diary.setAdhkarDone(companion.clock.current(now).day, p);
    }
    notifyListeners();
  }

  /// Seven days, oldest first.
  List<List<Slot>> get week => [
    for (var back = 6; back >= 0; back--) companion.clock.daysBack(now, back),
  ];

  @override
  void dispose() {
    diary.removeListener(_onDiary);
    super.dispose();
  }
}
