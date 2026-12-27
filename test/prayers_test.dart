import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/prayers.dart';
import 'package:timezone/timezone.dart' as tz;

import 'helpers.dart';

void main() {
  setUpAll(setUpZones);

  String hm(tz.TZDateTime t) =>
      '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

  test(
    'prayers of a day come in order and each ends where its time runs out',
    () {
      // Arrange
      final clock = PrayerClock(cities.first);

      // Act
      final day = clock.day(cairo(12, 0));

      // Assert
      expect(day.map((s) => s.prayer), Prayer.values);
      expect(day[0].end, clock.sunrise(cairo(12, 0)));
      expect(day[1].end, day[2].at);
      expect(day[2].end, day[3].at);
      expect(day[3].end, day[4].at);
      expect(day[4].end, clock.day(cairo(12, 0, day: 24)).first.at);
      expect(day.map((s) => s.day).toSet(), {'2026-12-23'});
    },
  );

  test('Cairo winter times match the season', () {
    // Arrange
    final clock = PrayerClock(cities.first);

    // Act
    final day = clock.day(cairo(12, 0));

    // Assert
    expect(day[0].at.hour, 5);
    expect(hm(day[1].at), startsWith('11:5'));
    expect(day[2].at.hour, 14);
    expect(day[3].at.hour, inInclusiveRange(16, 17));
    expect(day[4].at.hour, 18);
  });

  test('summer times follow daylight saving in Egypt', () {
    // Arrange
    final clock = PrayerClock(cities.first);

    // Act
    final dhuhr = clock.day(cairo(12, 0, month: 7))[1].at;

    // Assert
    expect(dhuhr.timeZoneOffset, const Duration(hours: 3));
    expect(dhuhr.hour, 13);
  });

  test('before fajr the current prayer is still last night isha', () {
    // Arrange
    final clock = PrayerClock(cities.first);

    // Act
    final slot = clock.current(cairo(2, 0));

    // Assert
    expect(slot.prayer, Prayer.isha);
    expect(slot.day, '2026-12-22');
  });

  test('a prayer becomes current at its exact minute', () {
    // Arrange
    final clock = PrayerClock(cities.first);
    final asr = slotOf(Prayer.asr);

    // Act
    final at = clock.current(asr.at);
    final before = clock.current(asr.at.subtract(const Duration(seconds: 1)));

    // Assert
    expect(at.prayer, Prayer.asr);
    expect(before.prayer, Prayer.dhuhr);
    expect(clock.next(asr.at).prayer, Prayer.maghrib);
  });

  test('after isha the next prayer is tomorrow fajr', () {
    // Arrange
    final clock = PrayerClock(cities.first);

    // Act
    final next = clock.next(cairo(23, 0));

    // Assert
    expect(next.prayer, Prayer.fajr);
    expect(next.day, '2026-12-24');
  });

  test('every city has a real time zone and five ordered prayers', () {
    for (final city in cities) {
      // Arrange
      final clock = PrayerClock(city);

      // Act
      final day = clock.day(clock.now(DateTime.utc(2026, 12, 23, 10)));

      // Assert
      for (var i = 1; i < day.length; i++) {
        expect(day[i].at.isAfter(day[i - 1].at), isTrue, reason: city.name);
      }
      expect(day[1].at.hour, inInclusiveRange(11, 12), reason: city.name);
      // All of them are north of the equator, where December days are short.
      final light = day[3].at.difference(day[0].end);
      expect(light.inMinutes, inInclusiveRange(590, 660), reason: city.name);
    }
  });

  test('the qibla is south east from Cairo and west from Doha', () {
    // Arrange
    City named(String n) => cities.firstWhere((c) => c.name == n);

    // Act
    final cairo = named('القاهرة').qibla;
    final doha = named('الدوحة').qibla;

    // Assert
    expect(cairo, closeTo(136, 1));
    expect(doha, closeTo(253, 2));
  });

  test('the sunnah prayers go with the prayer they come before or after', () {
    // Arrange
    final clock = PrayerClock(cities.first);

    // Act
    final sunan = {
      for (final s in clock.day(cairo(12, 0))) s.prayer: clock.sunan(s),
    };

    // Assert
    expect(sunan, {
      Prayer.fajr: [Sunnah.beforeFajr],
      Prayer.dhuhr: [Sunnah.beforeDhuhr, Sunnah.afterDhuhr],
      Prayer.asr: isEmpty,
      Prayer.maghrib: [Sunnah.afterMaghrib],
      Prayer.isha: [Sunnah.afterIsha, Sunnah.shaf, Sunnah.witr],
    });
  });

  test('tarawih starts on the eve of Ramadan and not on the eve of Eid', () {
    // Arrange
    final clock = PrayerClock(cities.first);

    // Act
    final nights = [
      for (final (month, day) in [(2, 6), (2, 7), (2, 8), (3, 7), (3, 8)])
        clock.sunan(ishaIn2027(month, day)).contains(Sunnah.tarawih),
    ];

    // Assert
    expect(nights, [false, true, true, true, false]);
  });

  test('Ramadan starts and ends at sunset', () {
    // Arrange
    final clock = PrayerClock(cities.first);
    final eve = clock.day(ishaIn2027(2, 7).at)[3].at;
    final last = clock.day(ishaIn2027(3, 8).at)[3].at;
    const minute = Duration(minutes: 1);

    // Act
    final around = [
      for (final sunset in [eve, last]) ...[
        clock.isRamadan(sunset.subtract(minute)),
        clock.isRamadan(sunset),
      ],
    ];

    // Assert
    expect(around, [false, true, true, false]);
  });

  test('tarawih follows the Hijri day chosen in the settings', () {
    // Arrange
    final clock = PrayerClock(cities.first, hijriShift: -1);

    // Act
    final nights = [
      for (final (month, day) in [(2, 7), (2, 8), (3, 8), (3, 9)])
        clock.sunan(ishaIn2027(month, day)).contains(Sunnah.tarawih),
    ];

    // Assert
    expect(nights, [false, true, true, false]);
  });

  group('Umm al-Qura isha', () {
    City named(String n) => cities.firstWhere((c) => c.name == n);
    // The minutes between maghrib and isha on a day of 2027.
    int gap(City city, int month, int day, {int shift = 0}) {
      final clock = PrayerClock(city, hijriShift: shift);
      final slots = clock.day(clock.now(DateTime.utc(2027, month, day, 10)));
      return slots[4].at.difference(slots[3].at).inMinutes;
    }

    test('waits two hours after maghrib in Ramadan only', () {
      // Arrange
      final saudi = [
        'مكة المكرمة',
        'المدينة المنورة',
        'الرياض',
        'جدة',
      ].map(named);

      for (final city in saudi) {
        // Act
        final gaps = [
          for (final (month, day) in [(2, 7), (2, 8), (3, 8), (3, 9)])
            gap(city, month, day),
        ];

        // Assert
        expect(gaps, [90, 120, 120, 90], reason: city.name);
      }
    });

    test('matches the published times for Makkah on the first day', () {
      // Arrange
      final clock = PrayerClock(named('مكة المكرمة'));

      // Act
      final isha = clock.day(clock.now(DateTime.utc(2027, 2, 8, 10)))[4].at;

      // Assert
      // 20:15 at api.aladhan.com, method 4
      expect(isha.hour * 60 + isha.minute, closeTo(20 * 60 + 15, 1));
    });

    test('follows the Hijri day chosen in the settings', () {
      // Arrange
      final makkah = named('مكة المكرمة');

      // Act
      final aDayLater = [
        for (final (month, day) in [(2, 8), (2, 9), (3, 9), (3, 10)])
          gap(makkah, month, day, shift: -1),
      ];

      // Assert
      expect(aDayLater, [90, 120, 120, 90]);
    });

    test('leaves the other cities as they are', () {
      // Arrange
      final others = ['القاهرة', 'الكويت', 'الدوحة'].map(named);

      for (final city in others) {
        // Act
        final change = gap(city, 2, 8) - gap(city, 2, 7);

        // Assert
        expect(change.abs(), lessThanOrEqualTo(1), reason: city.name);
      }
    });
  });
}
