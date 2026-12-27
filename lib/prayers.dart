import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:timezone/timezone.dart' as tz;

import 'hijri_dates.dart';

enum Prayer {
  fajr('الفجر'),
  dhuhr('الظهر'),
  asr('العصر'),
  maghrib('المغرب'),
  isha('العشاء');

  const Prayer(this.label);
  final String label;
}

/// The twelve rak'as the Prophet ﷺ kept to, then the prayers of the night.
enum Sunnah {
  beforeFajr(Prayer.fajr, 'سنة قبلها ركعتين'),
  beforeDhuhr(Prayer.dhuhr, 'سنة قبلها 4 ركعات'),
  afterDhuhr(Prayer.dhuhr, 'سنة بعدها ركعتين'),
  afterMaghrib(Prayer.maghrib, 'سنة بعدها ركعتين'),
  afterIsha(Prayer.isha, 'سنة بعدها ركعتين'),
  tarawih(Prayer.isha, 'التراويح'),
  shaf(Prayer.isha, 'الشفع'),
  witr(Prayer.isha, 'الوتر');

  const Sunnah(this.prayer, this.label);

  /// The prayer it goes with.
  final Prayer prayer;
  final String label;
}

/// One prayer on one day. [end] is when its time runs out.
class Slot {
  const Slot(this.day, this.prayer, this.at, this.end);
  final String day;
  final Prayer prayer;
  final tz.TZDateTime at;
  final tz.TZDateTime end;
}

class City {
  const City(this.name, this.latitude, this.longitude, this.zone, this.method);
  final String name;
  final double latitude;
  final double longitude;
  final String zone;
  final adhan.CalculationParameters Function() method;

  tz.Location get location => tz.getLocation(zone);

  /// Degrees clockwise from true north to the Kaaba.
  double get qibla => adhan.Qibla.qibla(adhan.Coordinates(latitude, longitude));
}

final cities = [
  City('القاهرة', 30.0444, 31.2357, 'Africa/Cairo', _egyptian),
  City('الإسكندرية', 31.2001, 29.9187, 'Africa/Cairo', _egyptian),
  City('المنصورة', 31.0409, 31.3785, 'Africa/Cairo', _egyptian),
  City('طنطا', 30.7865, 31.0004, 'Africa/Cairo', _egyptian),
  City('أسيوط', 27.1809, 31.1837, 'Africa/Cairo', _egyptian),
  City('أسوان', 24.0889, 32.8998, 'Africa/Cairo', _egyptian),
  City('مكة المكرمة', 21.4225, 39.8262, 'Asia/Riyadh', _ummAlQura),
  City('المدينة المنورة', 24.4686, 39.6142, 'Asia/Riyadh', _ummAlQura),
  City('الرياض', 24.7136, 46.6753, 'Asia/Riyadh', _ummAlQura),
  City('جدة', 21.4858, 39.1925, 'Asia/Riyadh', _ummAlQura),
  City('دبي', 25.2048, 55.2708, 'Asia/Dubai', _dubai),
  City('الكويت', 29.3759, 47.9774, 'Asia/Riyadh', _kuwait),
  City('الدوحة', 25.2854, 51.5310, 'Asia/Qatar', _qatar),
  City('عمّان', 31.9539, 35.9106, 'Asia/Amman', _worldLeague),
  City('القدس', 31.7683, 35.2137, 'Asia/Hebron', _egyptian),
];

adhan.CalculationParameters _egyptian() =>
    adhan.CalculationMethodParameters.egyptian();
adhan.CalculationParameters _ummAlQura() =>
    adhan.CalculationMethodParameters.ummAlQura();
adhan.CalculationParameters _dubai() =>
    adhan.CalculationMethodParameters.dubai();
adhan.CalculationParameters _kuwait() =>
    adhan.CalculationMethodParameters.kuwait();
adhan.CalculationParameters _qatar() =>
    adhan.CalculationMethodParameters.qatar();
adhan.CalculationParameters _worldLeague() =>
    adhan.CalculationMethodParameters.muslimWorldLeague();

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class PrayerClock {
  PrayerClock(this.city, {this.hijriShift = 0});
  final City city;
  final int hijriShift;
  final _cache = <String, List<tz.TZDateTime>>{};

  /// fajr, sunrise, dhuhr, asr, maghrib, isha
  List<tz.TZDateTime> _times(tz.TZDateTime day) =>
      _cache.putIfAbsent(dayKey(day), () {
        final method = city.method();
        if (method.method == adhan.CalculationMethod.ummAlQura &&
            hijriOf(day, shift: hijriShift).month == ramadan) {
          // Saudi Arabia leaves two hours after maghrib instead of 90 minutes.
          method.ishaInterval = 120;
        }
        final t = adhan.PrayerTimes(
          date: DateTime.utc(day.year, day.month, day.day, 12),
          coordinates: adhan.Coordinates(city.latitude, city.longitude),
          calculationParameters: method,
        );
        return [
          t.fajr,
          t.sunrise,
          t.dhuhr,
          t.asr,
          t.maghrib,
          t.isha,
        ].map((d) => tz.TZDateTime.from(d, city.location)).toList();
      });

  tz.TZDateTime _shift(tz.TZDateTime d, int days) =>
      tz.TZDateTime(city.location, d.year, d.month, d.day + days, 12);

  tz.TZDateTime now(DateTime instant) =>
      tz.TZDateTime.from(instant, city.location);

  tz.TZDateTime sunrise(tz.TZDateTime day) => _times(day)[1];

  /// A Hijri day starts at sunset, so the first tarawih comes on the eve of
  /// Ramadan and there is none on the eve of Eid.
  bool isRamadan(tz.TZDateTime now) {
    final evening = now.isBefore(_times(now)[4]) ? 0 : 1;
    final day = DateTime(now.year, now.month, now.day + evening);
    return hijriOf(day, shift: hijriShift).month == ramadan;
  }

  List<Sunnah> sunan(Slot slot) => [
    for (final s in Sunnah.values)
      if (s.prayer == slot.prayer &&
          (s != Sunnah.tarawih || isRamadan(slot.at)))
        s,
  ];

  List<Slot> day(tz.TZDateTime day) {
    final [fajr, sunrise, dhuhr, asr, maghrib, isha] = _times(day);
    final key = dayKey(day);
    return [
      Slot(key, Prayer.fajr, fajr, sunrise),
      Slot(key, Prayer.dhuhr, dhuhr, asr),
      Slot(key, Prayer.asr, asr, maghrib),
      Slot(key, Prayer.maghrib, maghrib, isha),
      Slot(key, Prayer.isha, isha, _times(_shift(day, 1))[0]),
    ];
  }

  List<Slot> daysBack(tz.TZDateTime now, int back) => day(_shift(now, -back));

  Slot current(tz.TZDateTime now) =>
      [...daysBack(now, 1), ...day(now)].lastWhere((s) => !s.at.isAfter(now));

  Slot next(tz.TZDateTime now) =>
      [...day(now), ...daysBack(now, -1)].firstWhere((s) => s.at.isAfter(now));
}
