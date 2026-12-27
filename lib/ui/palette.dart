import 'dart:math';

import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import '../prayers.dart';

const gold = Color(0xFFF2BE45);
const deepGreen = Color(0xFF0B3B2E);

/// The Quran and the adhkar stay in the system's naskh font, on Windows and on
/// Android in turn. Cairo has no glyphs for the pause marks.
const scripture = TextStyle(
  fontFamily: 'Segoe UI',
  fontFamilyFallback: ['sans-serif'],
);

/// The sky at the top of the header follows the time of day.
enum Phase {
  fajr(Color(0xFF17506E)),
  day(Color(0xFF0F5842)),
  asr(Color(0xFF574410)),
  maghrib(Color(0xFF74321F)),
  isha(Color(0xFF1B2A5C));

  const Phase(this.sky);
  final Color sky;
}

Phase phaseAt(PrayerClock clock, tz.TZDateTime now) =>
    switch (clock.current(now).prayer) {
      Prayer.fajr => now.isBefore(clock.sunrise(now)) ? Phase.fajr : Phase.day,
      Prayer.dhuhr => Phase.day,
      Prayer.asr => Phase.asr,
      Prayer.maghrib => Phase.maghrib,
      Prayer.isha => Phase.isha,
    };

ThemeData themeFor(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final surface = dark ? const Color(0xFF08130F) : const Color(0xFFFAF7F0);
  final ink = dark ? const Color(0xFFEDEAE2) : const Color(0xFF1D211E);
  final soft = dark ? const Color(0xFF1D3F2F) : const Color(0xFFD3EADB);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: deepGreen,
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xFF9AD3B0) : const Color(0xFF1C6646),
        onPrimary: dark ? const Color(0xFF06210F) : Colors.white,
        primaryContainer: soft,
        onPrimaryContainer: ink,
        secondaryContainer: soft,
        onSecondaryContainer: ink,
        tertiary: dark ? gold : const Color(0xFF805A00),
        surface: surface,
        onSurface: ink,
        onSurfaceVariant: dark
            ? const Color(0xFFAFBAB2)
            : const Color(0xFF57594F),
      );
  return ThemeData(
    fontFamily: 'Cairo',
    colorScheme: scheme,
    scaffoldBackgroundColor: surface,
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: dark ? const Color(0xFF10201A) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.primary.withValues(alpha: .14)),
      ),
    ),
  );
}

/// A dark green card with a faint pattern of eight pointed stars.
class PatternCard extends StatelessWidget {
  const PatternCard({super.key, required this.child, this.sky = deepGreen});
  final Widget child;
  final Color sky;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [sky, deepGreen],
      ),
    ),
    child: CustomPaint(
      painter: const _Stars(),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Padding(padding: const EdgeInsets.all(18), child: child),
      ),
    ),
  );
}

class _Stars extends CustomPainter {
  const _Stars();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = gold.withValues(alpha: .13);
    const step = 46.0;
    for (var y = step / 2; y < size.height + step; y += step) {
      for (var x = step / 2; x < size.width + step; x += step) {
        canvas.save();
        canvas.translate(x, y);
        for (var i = 0; i < 2; i++) {
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: 22, height: 22),
            line,
          );
          canvas.rotate(pi / 4);
        }
        canvas.drawCircle(Offset.zero, 6, line);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_Stars old) => false;
}

class SearchBox extends StatelessWidget {
  const SearchBox({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    onChanged: onChanged,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search_rounded),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

/// A scrolling column of cards.
class CardPage extends StatelessWidget {
  const CardPage(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
    children: [
      for (final c in children) ...[c, const SizedBox(height: 10)],
    ],
  );
}
