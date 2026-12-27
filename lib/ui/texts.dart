import 'package:timezone/timezone.dart' as tz;

String clockText(tz.TZDateTime t) {
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$hour:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'ص' : 'م'}';
}

String leftText(Duration d) {
  final minutes = (d.inSeconds / 60).ceil();
  final (h, m) = (minutes ~/ 60, minutes % 60);
  return [if (h > 0) '$h س', if (m > 0 || h == 0) '$m د'].join(' و');
}

/// 01:24:28, and never below zero.
String countdownText(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  return [
    s ~/ 3600,
    s ~/ 60 % 60,
    s % 60,
  ].map((n) => '$n'.padLeft(2, '0')).join(':');
}

const weekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String dateText(DateTime d) =>
    '${weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

String daysText(int n) => switch (n) {
  0 => 'النهارده',
  1 => 'بكرة',
  2 => 'بعد يومين',
  <= 10 => 'بعد $n أيام',
  _ => 'بعد $n يوم',
};
