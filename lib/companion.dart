import 'package:timezone/timezone.dart' as tz;

import 'adhkar.dart';
import 'diary.dart';
import 'hijri_dates.dart';
import 'prayers.dart';

enum Mood { sleeping, idle, waiting, calling, dhikr, happy }

enum Ask { none, prayed, kahf, pages, tarawih, witr }

/// What the robot is doing at one minute. A new [key] is a new announcement.
class Moment {
  const Moment(
    this.key,
    this.mood,
    this.title, {
    this.text = '',
    this.speech,
    this.recording,
    this.ask = Ask.none,
    this.slot,
  });
  final String key;
  final Mood mood;
  final String title;
  final String text;

  /// Null means a chime only.
  final String? speech;

  /// The zikr whose recording says exactly [text], if there is one.
  final int? recording;
  final Ask ask;
  final Slot? slot;

  /// The first call of a prayer, not the reminders after it.
  bool get isAdhan => mood == Mood.calling && key.endsWith('.0');

  bool get alerts =>
      mood == Mood.waiting || mood == Mood.calling || mood == Mood.dhikr;
}

const nagEvery = 15;

/// After the first call a reminder gives way, so the adhkar get their turn.
const nagShownFor = 5;
const maxNags = 6;
const zikrShownFor = 3;

class Companion {
  Companion(this.diary, this.adhkar) : clock = diary.clock;

  final Diary diary;
  final Adhkar adhkar;
  PrayerClock clock;

  void settingsChanged() => clock = diary.clock;

  Moment momentAt(tz.TZDateTime now) {
    final slot = clock.current(now);
    final next = clock.next(now);
    final owed = diary.mark(slot) == Mark.none && now.isBefore(slot.end);
    final elapsed = now.difference(slot.at).inMinutes;
    final name = slot.prayer.label;

    final left = next.at.difference(now);
    if (left <= Duration(minutes: diary.preMinutes)) {
      return Moment(
        'pre.${next.day}.${next.prayer.name}',
        Mood.waiting,
        'صلاة ${next.prayer.label} قربت',
        text: owed ? 'لسه معاك وقت تصلي $name' : 'جهّز نفسك واتوضى',
        ask: owed ? Ask.prayed : Ask.none,
        slot: owed ? slot : null,
      );
    }

    if (owed) {
      final nag = elapsed ~/ nagEvery;
      if (nag == 0 || (nag <= maxNags && elapsed % nagEvery < nagShownFor)) {
        return Moment(
          'call.${slot.day}.${slot.prayer.name}.$nag',
          Mood.calling,
          nag == 0 ? 'حان وقت صلاة $name' : 'فاكر صلاة $name؟',
          text: nag == 0 ? 'حيّ على الصلاة' : 'لسه الوقت معاك، قوم صلّي',
          speech: nag == 0 ? 'حان الآن موعد صلاة $name' : 'لا تنسَ صلاة $name',
          ask: Ask.prayed,
          slot: slot,
        );
      }
    }

    return _worship(slot, owed ? elapsed - nagShownFor : elapsed) ??
        _qiyam(slot, next, now) ??
        Moment(
          slot.prayer == Prayer.isha && elapsed >= 180 ? 'sleep' : 'idle',
          slot.prayer == Prayer.isha && elapsed >= 180
              ? Mood.sleeping
              : Mood.idle,
          'الصلاة الجاية ${next.prayer.label}',
          ask: owed ? Ask.prayed : Ask.none,
          slot: owed ? slot : null,
        );
  }

  Moment? _worship(Slot slot, int elapsed) {
    final isha = slot.prayer == Prayer.isha;
    if (isha) {
      if (elapsed >= 180) return null;
      if (_nightPrayer(slot, elapsed) case final prayer?) return prayer;
      if (elapsed >= 60 &&
          elapsed % 30 < zikrShownFor &&
          diary.pages(slot.day) < diary.targetPages) {
        return Moment(
          'wird.${slot.day}.${elapsed ~/ 30}',
          Mood.dhikr,
          'ورد القرآن',
          text: 'قريت ${diary.pages(slot.day)} من ${diary.targetPages} صفحات',
          ask: Ask.pages,
        );
      }
      if (elapsed >= 45 && elapsed < 45 + zikrShownFor && diary.fasting) {
        final fast = sunnahFast(
          DateTime(slot.at.year, slot.at.month, slot.at.day + 1),
          shift: diary.hijriShift,
        );
        if (fast != null) {
          return Moment(
            'fast.${slot.day}',
            Mood.dhikr,
            'صيام بكرة سنة',
            text: 'بكرة $fast، لو ناوي تصوم جهّز سحورك',
            speech: 'غدا $fast، وصيامه سنة',
          );
        }
      }
    }

    final every = diary.zikrMinutes;
    if (every <= 0 || elapsed < every || elapsed % every >= zikrShownFor) {
      return null;
    }
    final turn = elapsed ~/ every;
    final friday = slot.at.weekday == DateTime.friday && !isha;
    if (friday && turn % 3 == 0 && !diary.kahfDone(slot.day)) {
      return Moment(
        'kahf.${slot.day}.${slot.prayer.name}.$turn',
        Mood.dhikr,
        'جمعة مباركة',
        text: 'ما تنساش سورة الكهف',
        ask: Ask.kahf,
      );
    }

    var period = switch (slot.prayer) {
      Prayer.fajr => Period.morning,
      Prayer.dhuhr => Period.anytime,
      Prayer.asr || Prayer.maghrib => Period.evening,
      Prayer.isha => Period.sleep,
    };
    if (diary.adhkarDone(slot.day, period)) {
      // Whoever said the bedtime adhkar is on the way to sleep.
      if (isha) return null;
      period = Period.anytime;
    }
    final salawat = friday && period == Period.anytime;
    final list = salawat
        ? [adhkar[Period.anytime]!.firstWhere((z) => z.id == salawatId)]
        : adhkar[period]!;
    // Starts somewhere else each day, so a busy week still covers the list.
    final zikr =
        list[(turn + slot.prayer.index * 7 + slot.at.day * 5) % list.length];
    return Moment(
      'zikr.${slot.day}.${slot.prayer.name}.$turn',
      Mood.dhikr,
      switch (period) {
        Period.anytime => salawat ? 'صلِّ على النبي ﷺ' : 'وقت الذكر',
        _ => 'أذكار ${period.label}',
      },
      text: zikr.text,
      speech: zikr.isQuran ? null : zikr.text,
      recording: _isRecorded(zikr) ? zikr.id : null,
    );
  }

  /// Tarawih while the mosque prays it, witr before most people sleep.
  Moment? _nightPrayer(Slot isha, int elapsed) {
    bool due(int from, List<Sunnah> sunan) =>
        elapsed >= from &&
        elapsed < from + zikrShownFor &&
        sunan.any((s) => !diary.sunnahDone(isha, s));
    if (due(30, [Sunnah.tarawih]) && clock.isRamadan(isha.at)) {
      return Moment(
        'tarawih.${isha.day}',
        Mood.dhikr,
        'صلاة التراويح',
        text: 'رمضان كريم، ما تفوتش التراويح',
        speech: 'رمضان كريم، لا تنسَ صلاة التراويح',
        ask: Ask.tarawih,
      );
    }
    if (due(105, [Sunnah.shaf, Sunnah.witr])) {
      return Moment(
        'witr.${isha.day}',
        Mood.dhikr,
        'الشفع والوتر',
        text: 'اختم صلاتك بيهم قبل ما تنام',
        speech: 'لا تنسَ الشفع والوتر',
        ask: Ask.witr,
      );
    }
    return null;
  }

  /// A recording reads the morning wording. In the evening some differ.
  bool _isRecorded(Zikr zikr) => adhkar[Period.morning]!.every(
    (z) => z.id != zikr.id || z.text == zikr.text,
  );

  /// The last third of the night, for those who asked to be woken for it.
  Moment? _qiyam(Slot slot, Slot fajr, tz.TZDateTime now) {
    if (slot.prayer != Prayer.isha || !diary.qiyam) return null;
    final sunset = clock.current(slot.at.subtract(const Duration(minutes: 1)));
    final third = fajr.at.difference(sunset.at) ~/ 3;
    final since = now.difference(fajr.at.subtract(third)).inMinutes;
    if (since < 0 || since >= nagShownFor) return null;
    return Moment(
      'qiyam.${slot.day}',
      Mood.dhikr,
      'التلت الأخير من الليل',
      text: 'قوم صلّي ركعتين وادعي',
      speech: 'حان الآن الثلث الأخير من الليل',
    );
  }

  /// True once per alert, also across restarts.
  bool announce(Moment m) {
    if (!m.alerts || diary['set.last'] == m.key) return false;
    diary.put('set.last', m.key);
    return true;
  }

  /// First later minute whose alert differs from the one showing at [now].
  tz.TZDateTime nextAlert(tz.TZDateTime now) {
    final key = momentAt(now).key;
    var t = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    );
    for (var i = 0; i < 24 * 60; i++) {
      t = t.add(const Duration(minutes: 1));
      final m = momentAt(t);
      if (m.alerts && m.key != key) return t;
    }
    return t;
  }
}

const salawatId = 98;
