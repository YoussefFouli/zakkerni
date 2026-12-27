import 'dart:async';

import 'package:flutter/material.dart';

import '../companion.dart';
import '../diary.dart';
import '../hijri_dates.dart';
import '../mushaf.dart';
import '../prayers.dart';
import '../zikray.dart';
import 'palette.dart';
import 'robot.dart';
import 'texts.dart';

class TodayPage extends StatelessWidget {
  const TodayPage({super.key, required this.zikray, required this.onPrayed});
  final Zikray zikray;

  /// The prayer due now was ticked with the big button.
  final VoidCallback onPrayed;

  @override
  Widget build(BuildContext context) {
    final clock = zikray.companion.clock;
    final m = zikray.moment;
    final next = clock.next(zikray.now);
    final [fajr, ...others] = clock.day(zikray.now);
    final last = clock.current(zikray.now);
    final verseRef = verseOfDay(zikray.now);
    return CardPage([
      PatternCard(
        sky: phaseAt(clock, zikray.now).sky,
        child: _hero(context, next),
      ),
      if (m.ask == Ask.prayed)
        FilledButton.icon(
          onPressed: () {
            zikray.prayed(m.slot!);
            onPrayed();
          },
          icon: const Icon(Icons.check_rounded),
          label: Text('صليت ${m.slot!.prayer.label}'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
        ),
      // Witr can wait until fajr, when the day on the page is already the next.
      if (last.day != fajr.day)
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ListTile(title: Text('سنن العشاء، لحد الفجر')),
              _sunan(last),
            ],
          ),
        ),
      _prayer(context, fajr, isNext: fajr.at == next.at),
      _sunrise(context, clock),
      for (final s in others) _prayer(context, s, isNext: s.at == next.at),
      PatternCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'آية اليوم',
              style: TextStyle(color: gold, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              verse(verseRef.surah, verseRef.verse),
              style: scripture.copyWith(fontSize: 18, height: 1.9),
            ),
            Text(
              '${surahName(verseRef.surah)}: ${verseRef.verse}',
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _hero(BuildContext context, Slot next) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              zikray.companion.clock.isRamadan(zikray.now)
                  ? '${zikray.diary.city.name}، رمضان كريم'
                  : zikray.diary.city.name,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 4),
            Text(
              'الصلاة الجاية: ${next.prayer.label}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            Countdown(zikray: zikray, until: next.at),
            Text(
              '${hijriOf(zikray.now, shift: zikray.diary.hijriShift)} هـ',
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
      Robot(mood: zikray.mood, accent: gold, size: 92),
    ],
  );

  Widget _sunrise(BuildContext context, PrayerClock clock) {
    final muted = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text('الشروق', style: muted)),
          Text(clockText(clock.sunrise(zikray.now)), style: muted),
          // Lines up with the times above and below, which have a tick box.
          const SizedBox(width: 56),
        ],
      ),
    );
  }

  Widget _prayer(BuildContext context, Slot s, {required bool isNext}) {
    final come = !s.at.isAfter(zikray.now);
    return Card(
      color: isNext ? Theme.of(context).colorScheme.primaryContainer : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CheckboxListTile(
            value: zikray.diary.mark(s) != Mark.none,
            onChanged: come
                ? (v) => v! ? zikray.prayed(s) : zikray.diary.clearPrayed(s)
                : null,
            checkboxShape: const CircleBorder(),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: DefaultTextStyle.merge(
              style: TextStyle(
                fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              child: Row(
                children: [
                  Expanded(child: Text(s.prayer.label)),
                  Text(clockText(s.at)),
                ],
              ),
            ),
          ),
          _sunan(s),
        ],
      ),
    );
  }

  /// The prayers around [slot], ticked like it once its time has come.
  Widget _sunan(Slot slot) {
    final sunan = zikray.companion.clock.sunan(slot);
    if (sunan.isEmpty) return const SizedBox.shrink();
    final come = !slot.at.isAfter(zikray.now);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 8,
        children: [
          for (final s in sunan)
            FilterChip(
              label: Text(s.label),
              tooltip: '${slot.prayer.label}، ${s.label}',
              selected: zikray.diary.sunnahDone(slot, s),
              onSelected: come
                  ? (v) => zikray.diary.setSunnah(slot, s, done: v)
                  : null,
            ),
        ],
      ),
    );
  }
}

/// Counts the seconds by itself, so the rest of the page is not rebuilt.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.zikray, required this.until});
  final Zikray zikray;
  final DateTime until;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  late final _timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.until.difference(widget.zikray.instant);
    return Semantics(
      label: 'باقي ${leftText(left)}',
      excludeSemantics: true,
      child: Text(
        countdownText(left),
        textDirection: TextDirection.ltr,
        style: const TextStyle(
          color: gold,
          fontSize: 34,
          fontWeight: FontWeight.w800,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
