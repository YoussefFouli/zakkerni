import 'dart:math';

import 'package:flutter/material.dart';

import '../prayers.dart';
import 'palette.dart';

/// Where the top of the phone points, in degrees from true north.
typedef Compass = Stream<double> Function(City city);

const _closeEnough = 5;

/// Signed degrees to turn, between -180 and 180.
double turnTo(double qibla, double heading) =>
    (qibla - heading + 540) % 360 - 180;

class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key, required this.city, this.compass});
  final City city;
  final Compass? compass;

  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> {
  late final _headings = widget.compass?.call(widget.city);

  @override
  Widget build(BuildContext context) => StreamBuilder<double>(
    stream: _headings,
    builder: (context, snapshot) {
      final qibla = widget.city.qibla;
      final heading = snapshot.data;
      final turn = turnTo(qibla, heading ?? 0);
      final facing = heading != null && turn.abs() <= _closeEnough;
      final none =
          heading == null &&
          (_headings == null ||
              snapshot.hasError ||
              snapshot.connectionState == ConnectionState.done);
      final text = Theme.of(context).textTheme;
      return CardPage([
        Center(
          child: SizedBox.square(
            dimension: 290,
            child: CustomPaint(
              painter: _Dial(
                north: -(heading ?? 0) * pi / 180,
                qibla: turn * pi / 180,
                facing: facing,
                scheme: Theme.of(context).colorScheme,
              ),
            ),
          ),
        ),
        Text(
          heading == null
              ? 'القبلة على ${qibla.round()} درجة من الشمال'
              : facing
              ? 'إنت في اتجاه القبلة'
              : 'لِف ${turn > 0 ? 'يمين' : 'شمال'} ${turn.abs().round()} درجة',
          textAlign: TextAlign.center,
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          none
              ? 'الجهاز ده مفيهوش بوصلة. الزاوية من الشمال الحقيقي، مع عقارب الساعة.'
              : 'امسك الموبايل مفرود وبعيد عن المعادن. لو الاتجاه مش ثابت حرّكه على شكل 8.',
          textAlign: TextAlign.center,
        ),
        Text(
          'محسوبة من ${widget.city.name}. لو إنت في مدينة تانية غيّرها من الإعدادات.',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
      ]);
    },
  );
}

class _Dial extends CustomPainter {
  const _Dial({
    required this.north,
    required this.qibla,
    required this.facing,
    required this.scheme,
  });

  /// Radians clockwise from the top of the screen.
  final double north;
  final double qibla;
  final bool facing;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    Offset at(double angle, double radius) =>
        center + Offset(sin(angle), -cos(angle)) * radius;

    canvas.drawCircle(center, r, Paint()..color = deepGreen);
    canvas.drawCircle(
      center,
      r - 3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = facing ? 6 : 2
        ..color = facing ? gold : Colors.white24,
    );
    for (var d = 0; d < 360; d += 15) {
      final a = north + d * pi / 180;
      canvas.drawLine(
        at(a, r - 12),
        at(a, r - (d % 90 == 0 ? 26 : 19)),
        Paint()
          ..strokeWidth = 2
          ..color = Colors.white54,
      );
    }
    for (final (i, name) in const ['ش', 'ق', 'ج', 'غ'].indexed) {
      final label = TextPainter(
        text: TextSpan(
          text: name,
          style: const TextStyle(
            color: Colors.white,
            fontFamily: 'Cairo',
            fontSize: 18,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      label.paint(
        canvas,
        at(north + i * pi / 2, r - 42) - label.size.center(Offset.zero),
      );
      label.dispose();
    }

    final needle = Path()
      ..moveTo(at(qibla, r - 62).dx, at(qibla, r - 62).dy)
      ..lineTo(at(qibla + pi / 2, 11).dx, at(qibla + pi / 2, 11).dy)
      ..lineTo(at(qibla + pi, 26).dx, at(qibla + pi, 26).dy)
      ..lineTo(at(qibla - pi / 2, 11).dx, at(qibla - pi / 2, 11).dy)
      ..close();
    canvas.drawPath(needle, Paint()..color = gold);

    canvas.save();
    canvas.translate(at(qibla, r - 62).dx, at(qibla, r - 62).dy);
    canvas.rotate(qibla);
    canvas.drawRect(
      const Rect.fromLTWH(-13, -13, 26, 26),
      Paint()..color = Colors.black,
    );
    canvas.drawRect(const Rect.fromLTWH(-13, -7, 26, 5), Paint()..color = gold);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Dial old) =>
      old.north != north || old.qibla != qibla || old.scheme != scheme;
}
