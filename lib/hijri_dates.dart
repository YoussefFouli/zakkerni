import 'package:hijri/hijri_calendar.dart';

const hijriMonths = [
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

const ramadan = 9;

class HijriDate {
  const HijriDate(this.year, this.month, this.day);
  final int year;
  final int month;
  final int day;

  @override
  String toString() => '$day ${hijriMonths[month - 1]} $year';
}

/// Umm al-Qura dates. Countries that sight the moon can be a day off, so
/// [shift] moves the date by that many days.
HijriDate hijriOf(DateTime day, {int shift = 0}) {
  final d = DateTime(day.year, day.month, day.day + shift);
  final h = HijriCalendar.fromDate(d);
  return HijriDate(h.hYear, h.hMonth, h.hDay);
}

DateTime gregorianOf(HijriDate h, {int shift = 0}) {
  final d = HijriCalendar().hijriToGregorian(h.year, h.month, h.day);
  return DateTime.utc(d.year, d.month, d.day - shift);
}

int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

typedef Occasion = ({String name, HijriDate date, int daysLeft});

const _occasions = [
  (1, 1, 'رأس السنة الهجرية'),
  (1, 10, 'عاشوراء'),
  (9, 1, 'أول رمضان'),
  (10, 1, 'عيد الفطر'),
  (12, 9, 'يوم عرفة'),
  (12, 10, 'عيد الأضحى'),
];

/// Each occasion's next date, nearest first. The white days come monthly.
List<Occasion> occasionsAfter(DateTime today, {int shift = 0}) {
  final now = hijriOf(today, shift: shift);
  Occasion next(int month, int day, String name) {
    for (var year = now.year; ; year++) {
      final date = HijriDate(year, month, day);
      final left = daysBetween(today, gregorianOf(date, shift: shift));
      if (left >= 0) return (name: name, date: date, daysLeft: left);
    }
  }

  // In Ramadan they are fasted anyway, and 13 Dhu al-Hijja is still Eid.
  var white = now.day <= 13 ? now.month : now.month + 1;
  while (white % 12 == ramadan || white % 12 == 0) {
    white++;
  }
  final whiteYear = now.year + (white - 1) ~/ 12;
  final whiteDate = HijriDate(whiteYear, (white - 1) % 12 + 1, 13);
  return [
    (
      name: 'أول الأيام البيض',
      date: whiteDate,
      daysLeft: daysBetween(today, gregorianOf(whiteDate, shift: shift)),
    ),
    for (final (month, day, name) in _occasions) next(month, day, name),
  ]..sort((a, b) => a.daysLeft - b.daysLeft);
}

/// What makes [day] one of the days the Prophet ﷺ fasted by choice, or null.
/// Ramadan is not a choice, and the Eids are not fasted.
String? sunnahFast(DateTime day, {int shift = 0}) {
  final h = hijriOf(day, shift: shift);
  return switch ((h.month, h.day)) {
    (ramadan, _) || (10, 1) || (12, >= 10 && <= 13) => null,
    (12, 9) => 'يوم عرفة',
    (1, 9) => 'يوم تاسوعاء',
    (1, 10) => 'يوم عاشوراء',
    (_, >= 13 && <= 15) => 'من الأيام البيض',
    _ => switch (day.weekday) {
      DateTime.monday => 'يوم الاثنين',
      DateTime.thursday => 'يوم الخميس',
      _ => null,
    },
  };
}

/// The days of this Ramadan, or of the next one once it has passed.
List<DateTime> ramadanDays(DateTime today, {int shift = 0}) {
  final now = hijriOf(today, shift: shift);
  final year = now.month > ramadan ? now.year + 1 : now.year;
  final first = gregorianOf(HijriDate(year, ramadan, 1), shift: shift);
  final eid = gregorianOf(HijriDate(year, ramadan + 1, 1), shift: shift);
  return [
    for (var i = 0; i < daysBetween(first, eid); i++)
      DateTime.utc(first.year, first.month, first.day + i),
  ];
}
