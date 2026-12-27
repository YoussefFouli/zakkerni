import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import '../hijri_dates.dart';
import '../zikray.dart';
import 'palette.dart';
import 'texts.dart';

class HijriPage extends StatefulWidget {
  const HijriPage({super.key, required this.zikray});
  final Zikray zikray;

  @override
  State<HijriPage> createState() => _HijriPageState();
}

class _HijriPageState extends State<HijriPage> {
  DateTime? _picked;

  int get _shift => widget.zikray.diary.hijriShift;

  Future<void> _pick() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _picked ?? widget.zikray.now,
      // What the Umm al-Qura tables cover.
      firstDate: DateTime(1938),
      lastDate: DateTime(2076),
    );
    if (day != null && mounted) setState(() => _picked = day);
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.zikray.now;
    final text = Theme.of(context).textTheme;
    final picked = _picked;
    final month = ramadanDays(now, shift: _shift);
    return CardPage([
      PatternCard(
        child: Column(
          children: [
            Text(
              '${hijriOf(now, shift: _shift)} هـ',
              style: const TextStyle(
                color: gold,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text('${dateText(now)} ${now.year}'),
          ],
        ),
      ),
      Card(
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          onTap: _pick,
          leading: const Icon(Icons.swap_horiz_rounded),
          title: const Text('حوّل تاريخ ميلادي لهجري'),
          subtitle: picked == null
              ? null
              : Text(
                  '${dateText(picked)} ${picked.year}: ${hijriOf(picked, shift: _shift)} هـ',
                ),
        ),
      ),
      Text('مناسبات جاية', style: text.titleMedium),
      Card(
        child: Column(
          children: [
            for (final o in occasionsAfter(now, shift: _shift))
              ListTile(
                title: Text(o.name),
                subtitle: Text('${o.date}'),
                trailing: Text(daysText(o.daysLeft)),
              ),
          ],
        ),
      ),
      Text(
        'إمساكية رمضان ${hijriOf(month.first, shift: _shift).year}',
        style: text.titleMedium,
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _imsakiyya(context, month),
        ),
      ),
      Text(
        'حسب تقويم أم القرى ومواقيت ${widget.zikray.diary.city.name}. بداية الشهر برؤية الهلال، فلو بلدك فرقت يوم عدّلها من الإعدادات.',
        style: text.bodySmall,
      ),
    ]);
  }

  Widget _imsakiyya(BuildContext context, List<DateTime> month) {
    final clock = widget.zikray.companion.clock;
    final now = widget.zikray.now;
    Widget cell(String s, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      child: Text(
        s,
        style: bold ? const TextStyle(fontWeight: FontWeight.w800) : null,
      ),
    );
    return Table(
      columnWidths: const {0: FlexColumnWidth(.5), 1: FlexColumnWidth(1.7)},
      children: [
        TableRow(
          children: [
            for (final h in const ['', 'اليوم', 'الفجر', 'الإفطار'])
              cell(h, bold: true),
          ],
        ),
        for (final (i, d) in month.indexed)
          () {
            final slots = clock.day(
              tz.TZDateTime(now.location, d.year, d.month, d.day, 12),
            );
            final today = daysBetween(now, d) == 0;
            return TableRow(
              decoration: today
                  ? BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    )
                  : null,
              children: [
                cell('${i + 1}', bold: today),
                cell(dateText(d), bold: today),
                cell(clockText(slots.first.at), bold: today),
                cell(clockText(slots[3].at), bold: today),
              ],
            );
          }(),
      ],
    );
  }
}
