import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/hijri_dates.dart';
import 'package:zikray/names.dart';

void main() {
  test('known Umm al-Qura dates are right both ways', () {
    // Arrange
    final known = {
      DateTime.utc(2026, 2, 18): '1 رمضان 1447',
      DateTime.utc(2026, 3, 20): '1 شوال 1447',
      DateTime.utc(2026, 6, 16): '1 محرم 1448',
      DateTime.utc(2026, 5, 27): '10 ذو الحجة 1447',
    };

    known.forEach((day, text) {
      // Act
      final hijri = hijriOf(day);

      // Assert
      expect('$hijri', text);
      expect(gregorianOf(hijri), day);
    });
  });

  test('a country that starts a day later sees yesterday\'s date', () {
    // Arrange
    final day = DateTime.utc(2026, 2, 18);

    // Act
    final later = hijriOf(day, shift: -1);
    final back = gregorianOf(const HijriDate(1447, ramadan, 1), shift: -1);

    // Assert
    expect('$later', '29 شعبان 1447');
    expect(back, DateTime.utc(2026, 2, 19));
    expect(ramadanDays(day, shift: -1).first, back);
  });

  test('the converter works at both ends of the date picker', () {
    // Arrange
    final first = DateTime(1938);
    final last = DateTime(2076);

    // Act
    final texts = [
      for (final shift in [-1, 0, 1])
        for (final d in [first, last]) hijriOf(d, shift: shift),
    ];

    // Assert
    expect('${texts[2]}', '29 شوال 1356');
    expect('${texts[3]}', '24 محرم 1499');
    expect(texts.map((h) => h.day), everyElement(inInclusiveRange(1, 30)));
  });

  test('Ramadan is this one until it ends, then the next', () {
    // Arrange
    final lastDay = DateTime.utc(2026, 3, 19);

    // Act
    final during = ramadanDays(lastDay);
    final after = ramadanDays(DateTime.utc(2026, 3, 20));

    // Assert
    expect(during.first, DateTime.utc(2026, 2, 18));
    expect(during.last, lastDay);
    expect(during, hasLength(30));
    expect(hijriOf(after.first).year, 1448);
  });

  test('occasions come nearest first and today counts as today', () {
    // Arrange
    final arafah = DateTime.utc(2026, 5, 26);

    // Act
    final list = occasionsAfter(arafah);
    final left = {for (final o in list) o.name: o.daysLeft};

    // Assert
    expect(list.first.name, 'يوم عرفة');
    expect(left['يوم عرفة'], 0);
    expect(left['عيد الأضحى'], 1);
    expect(left['رأس السنة الهجرية'], 21);
    expect(left['عاشوراء'], 30);
    expect(
      list.map((o) => o.daysLeft),
      orderedEquals([...left.values]..sort()),
    );
    // Those already past this year come next year.
    expect(
      {for (final o in list) o.name: '${o.date}'},
      {
        'يوم عرفة': '9 ذو الحجة 1447',
        'عيد الأضحى': '10 ذو الحجة 1447',
        'رأس السنة الهجرية': '1 محرم 1448',
        'عاشوراء': '10 محرم 1448',
        'أول الأيام البيض': '13 محرم 1448',
        'أول رمضان': '1 رمضان 1448',
        'عيد الفطر': '1 شوال 1448',
      },
    );
  });

  test('the white days skip Ramadan and the Eid days of Dhu al-Hijja', () {
    // Arrange
    HijriDate white(DateTime day) => occasionsAfter(
      day,
    ).firstWhere((o) => o.name == 'أول الأيام البيض').date;

    // Act
    final inRajab = white(DateTime.utc(2026, 12, 22));
    final past = white(DateTime.utc(2026, 12, 23));
    final beforeRamadan = white(gregorianOf(const HijriDate(1447, 8, 14)));
    final beforeHajj = white(gregorianOf(const HijriDate(1447, 11, 14)));
    final early = white(gregorianOf(const HijriDate(1447, 11, 5)));

    // Assert
    expect('$inRajab', '13 رجب 1448');
    expect('$past', '13 شعبان 1448');
    expect('$beforeRamadan', '13 شوال 1447');
    expect('$beforeHajj', '13 محرم 1448');
    expect('$early', '13 ذو القعدة 1447');
  });

  test('days are counted by date, not by hours', () {
    // Arrange
    final night = DateTime(2026, 12, 23, 23, 50);

    // Act
    final left = daysBetween(night, DateTime(2026, 12, 24, 0, 5));

    // Assert
    expect(left, 1);
  });

  test('there are ninety nine names, each once and with a meaning', () {
    // Arrange
    final all = names.map((n) => n.$1);

    // Act
    final unique = all.toSet();

    // Assert
    expect(unique, hasLength(99));
    expect(all.first, 'الرحمن');
    expect(all.last, 'الصبور');
    expect(names.where((n) => n.$2.isEmpty), isEmpty);
  });

  test('the days of recommended fasting, and those that are not fasted', () {
    // Arrange
    DateTime on(int year, int month, int day) =>
        gregorianOf(HijriDate(year, month, day));
    final days = {
      'a Monday': DateTime(2026, 12, 21),
      'a Tuesday': DateTime(2026, 12, 29),
      'a Thursday': DateTime(2026, 12, 31),
      '13 Rajab': on(1448, 7, 13),
      '15 Rajab': on(1448, 7, 15),
      '14 Ramadan': on(1448, 9, 14),
      'Eid al-Fitr': on(1448, 10, 1),
      'Arafa': on(1448, 12, 9),
      'Eid al-Adha': on(1448, 12, 10),
      '13 Dhu al-Hijja': on(1448, 12, 13),
      '14 Dhu al-Hijja': on(1448, 12, 14),
      'Tasua': on(1448, 1, 9),
      'Ashura': on(1448, 1, 10),
    };

    // Act
    final fasts = days.map((name, day) => MapEntry(name, sunnahFast(day)));

    // Assert
    expect(fasts, {
      'a Monday': 'يوم الاثنين',
      'a Tuesday': null,
      'a Thursday': 'يوم الخميس',
      '13 Rajab': 'من الأيام البيض',
      '15 Rajab': 'من الأيام البيض',
      '14 Ramadan': null,
      'Eid al-Fitr': null,
      'Arafa': 'يوم عرفة',
      'Eid al-Adha': null,
      '13 Dhu al-Hijja': null,
      '14 Dhu al-Hijja': 'من الأيام البيض',
      'Tasua': 'يوم تاسوعاء',
      'Ashura': 'يوم عاشوراء',
    });
  });

  test('an Eid is never offered for fasting, whatever its weekday', () {
    // Arrange
    final eids = [
      for (var year = 1448; year < 1470; year++) ...[
        HijriDate(year, 10, 1),
        for (var day = 10; day <= 13; day++) HijriDate(year, 12, day),
      ],
    ];
    final weekdays = {for (final d in eids) gregorianOf(d).weekday};

    // Act
    final offered = eids.where((d) => sunnahFast(gregorianOf(d)) != null);

    // Assert
    expect(weekdays, containsAll([DateTime.monday, DateTime.thursday]));
    expect(offered, isEmpty);
  });

  test('sighting the moon a day later moves the white days with it', () {
    // Arrange
    final day = gregorianOf(const HijriDate(1448, 7, 13));

    // Act
    final late = sunnahFast(
      DateTime(day.year, day.month, day.day + 3),
      shift: -1,
    );

    // Assert
    expect(late, 'من الأيام البيض');
  });
}
