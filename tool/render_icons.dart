// Redraws the logo and every app icon, the robot's face held by a crescent:
//   flutter test tool/render_icons.dart
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/ui/palette.dart';

const _light = Color(0xFFFFE6A3);

/// Drawn in a box of 100 by 100.
void _logo(Canvas canvas) {
  const moon = Offset(48, 52);
  canvas.drawPath(
    Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moon, radius: 38)),
      Path()..addOval(
        Rect.fromCircle(center: moon + const Offset(12, -10.5), radius: 31),
      ),
    ),
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(25, 10),
        const Offset(75, 90),
        [_light, gold, const Color(0xFFD99A1E)],
        [0, .45, 1],
      ),
  );

  final visor = Rect.fromCenter(
    center: const Offset(60, 43.5),
    width: 37,
    height: 26,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(visor.inflate(4), const Radius.circular(15.5)),
    Paint()
      ..shader = ui.Gradient.linear(visor.topCenter, visor.bottomCenter, [
        Colors.white,
        const Color(0xFFDCE8E1),
      ]),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(visor, const Radius.circular(12)),
    Paint()..color = const Color(0xFF06231B),
  );
  for (final side in [-7.5, 7.5]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: visor.center + Offset(side, -2),
          width: 5.6,
          height: 9.6,
        ),
        const Radius.circular(2.8),
      ),
      Paint()..color = _light,
    );
  }
  canvas.drawArc(
    Rect.fromCenter(
      center: visor.center + const Offset(0, 3.8),
      width: 9,
      height: 7,
    ),
    .25,
    pi - .5,
    false,
    Paint()
      ..color = _light
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round,
  );
}

Future<List<int>> _png(int px, {bool tile = true, double fill = 1}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(px / 100);
  if (tile) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 100, 100),
        const Radius.circular(22),
      ),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(100, 100), [
          const Color(0xFF17694F),
          const Color(0xFF07291F),
        ]),
    );
  }
  canvas.translate(50 * (1 - fill), 50 * (1 - fill));
  canvas.scale(fill);
  _logo(canvas);
  final image = await recorder.endRecording().toImage(px, px);
  return (await image.toByteData(
    format: ui.ImageByteFormat.png,
  ))!.buffer.asUint8List();
}

/// An .ico holding PNG images.
List<int> _ico(Map<int, List<int>> images) {
  List<int> le(int v, int bytes) => [
    for (var i = 0; i < bytes; i++) v >> (8 * i) & 0xFF,
  ];
  var offset = 6 + 16 * images.length;
  final head = [...le(0, 2), ...le(1, 2), ...le(images.length, 2)];
  final body = <int>[];
  images.forEach((px, png) {
    head.addAll([
      px % 256,
      px % 256,
      0,
      0,
      ...le(1, 2),
      ...le(32, 2),
      ...le(png.length, 4),
      ...le(offset, 4),
    ]);
    offset += png.length;
    body.addAll(png);
  });
  return [...head, ...body];
}

void main() => test('render icons', () async {
  const res = 'android/app/src/main/res';
  for (final (name, scale) in [
    ('mdpi', 1.0),
    ('hdpi', 1.5),
    ('xhdpi', 2.0),
    ('xxhdpi', 3.0),
    ('xxxhdpi', 4.0),
  ]) {
    File(
      '$res/mipmap-$name/ic_launcher.png',
    ).writeAsBytesSync(await _png((48 * scale).round()));
    File('$res/mipmap-$name/ic_launcher_foreground.png').writeAsBytesSync(
      await _png((108 * scale).round(), tile: false, fill: .68),
    );
  }
  File('assets/logo.png').writeAsBytesSync(await _png(1024));
  File('assets/tray.ico').writeAsBytesSync(
    _ico({
      for (final px in [16, 32, 48]) px: await _png(px),
    }),
  );
  File('windows/runner/resources/app_icon.ico').writeAsBytesSync(
    _ico({
      for (final px in [16, 32, 48, 256]) px: await _png(px),
    }),
  );
});
