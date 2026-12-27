import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../companion.dart';

class Robot extends StatefulWidget {
  const Robot({
    super.key,
    required this.mood,
    required this.accent,
    this.waving = false,
    this.size = 112,
  });
  final Mood mood;
  final Color accent;
  final bool waving;
  final double size;

  @override
  State<Robot> createState() => _RobotState();
}

class _RobotState extends State<Robot> with TickerProviderStateMixin {
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
  );
  Timer? _blinker;

  bool get _lively =>
      widget.waving ||
      !(widget.mood == Mood.idle || widget.mood == Mood.sleeping);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settle();
  }

  @override
  void didUpdateWidget(Robot old) {
    super.didUpdateWidget(old);
    _settle();
  }

  /// Nothing animates while idle except a blink: the robot is on screen all day.
  void _settle() {
    final still = MediaQuery.disableAnimationsOf(context);
    if (_lively && !still) {
      if (!_move.isAnimating) _move.repeat();
    } else {
      _move
        ..stop()
        ..value = 0;
    }
    if (still || widget.mood == Mood.sleeping) {
      _blinker?.cancel();
      _blinker = null;
    } else {
      _blinker ??= Timer.periodic(const Duration(seconds: 5), (_) async {
        await _blink.forward();
        if (mounted) await _blink.reverse();
      });
    }
  }

  @override
  void dispose() {
    _blinker?.cancel();
    _move.dispose();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: RobotPainter(
        mood: widget.mood,
        accent: widget.accent,
        waving: widget.waving,
        move: _move,
        blink: _blink,
      ),
    ),
  );
}

class RobotPainter extends CustomPainter {
  RobotPainter({
    required this.mood,
    required this.accent,
    this.waving = false,
    this.move = const AlwaysStoppedAnimation(0),
    this.blink = const AlwaysStoppedAnimation(0),
  }) : super(repaint: Listenable.merge([move, blink]));

  final Mood mood;
  final Color accent;
  final bool waving;
  final Animation<double> move;
  final Animation<double> blink;

  static const _visor = Color(0xFF141A2C);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    final wave = sin(move.value * 2 * pi);
    final glow = mood == Mood.sleeping ? accent.withValues(alpha: .5) : accent;
    final eyes = Color.lerp(accent, Colors.white, .55)!;
    final lift = mood == Mood.happy ? -5 * wave.abs() : wave * 1.8;
    final shell = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white, Color(0xFFD7DEEB)],
      ).createShader(const Rect.fromLTWH(0, 20, 120, 90));
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x33203050);

    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(60, 113),
        width: 54 + lift,
        height: 7,
      ),
      Paint()..color = const Color(0x2E0B1020),
    );
    canvas.translate(0, lift);

    // Antenna: a crescent that lights up when a prayer is due.
    canvas.drawLine(
      const Offset(60, 26),
      const Offset(60, 18),
      Paint()
        ..color = const Color(0xFFB9C3D6)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    if (mood == Mood.calling || mood == Mood.waiting) {
      canvas.drawCircle(
        const Offset(60, 11),
        11 + 2 * wave,
        Paint()
          ..color = accent.withValues(alpha: .35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(60, 11), radius: 7.5)),
        Path()..addOval(
          Rect.fromCircle(center: const Offset(63.2, 9.4), radius: 6.2),
        ),
      ),
      Paint()..color = glow,
    );

    // Arms.
    final arm = Paint()
      ..color = const Color(0xFFC6D0E1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    final raised = waving || mood == Mood.calling || mood == Mood.happy;
    canvas.drawPath(
      Path()
        ..moveTo(86, 88)
        ..quadraticBezierTo(
          100,
          raised ? 84 : 92,
          raised ? 104 + 3 * wave : 97,
          raised ? 68 : 102,
        ),
      arm,
    );
    canvas.drawPath(
      Path()
        ..moveTo(34, 88)
        ..quadraticBezierTo(20, 92, 23, mood == Mood.dhikr ? 94 : 102),
      arm,
    );

    // Body and head.
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(35, 76, 50, 32),
      const Radius.circular(15),
    );
    canvas
      ..drawRRect(body, shell)
      ..drawRRect(body, edge)
      ..drawCircle(const Offset(60, 93), 4.5, Paint()..color = glow);
    final head = RRect.fromRectAndRadius(
      const Rect.fromLTWH(22, 25, 76, 54),
      const Radius.circular(25),
    );
    canvas
      ..drawRRect(head, shell)
      ..drawRRect(head, edge)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(29, 33, 62, 38),
          const Radius.circular(18),
        ),
        Paint()..color = _visor,
      );
    _face(canvas, eyes);
    if (mood == Mood.dhikr) _beads(canvas);
  }

  void _face(Canvas canvas, Color color) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
    for (final x in [47.0, 73.0]) {
      switch (mood) {
        case Mood.sleeping:
          canvas.drawArc(Rect.fromLTWH(x - 6, 45, 12, 9), 0, pi, false, line);
        case Mood.happy || Mood.dhikr:
          canvas.drawArc(Rect.fromLTWH(x - 6, 47, 12, 11), pi, pi, false, line);
        default:
          final tall = mood == Mood.calling ? 15.0 : 12.0;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(x, 50),
                width: 9,
                height: max(2, tall * (1 - blink.value)),
              ),
              const Radius.circular(5),
            ),
            Paint()..color = color,
          );
      }
    }
    if (mood != Mood.sleeping) {
      canvas.drawArc(
        Rect.fromLTWH(54, mood == Mood.happy ? 56 : 58, 12, 7),
        .25,
        pi - .5,
        false,
        line..strokeWidth = 2.4,
      );
    }
  }

  void _beads(Canvas canvas) {
    for (var i = 0; i < 11; i++) {
      final a = (i / 11 + move.value) * 2 * pi;
      canvas.drawCircle(
        Offset(20 + 8 * cos(a), 101 + 9 * sin(a)),
        2.6,
        Paint()..color = i == 0 ? Colors.white : accent,
      );
    }
  }

  @override
  bool shouldRepaint(RobotPainter old) =>
      old.mood != mood || old.accent != accent || old.waving != waving;
}
