import 'package:flutter/material.dart';

import '../adhkar.dart';
import '../companion.dart';
import '../zikray.dart';
import 'bubble.dart';
import 'palette.dart';
import 'robot.dart';

const robotBox = Size(116, 120);
const _bubbleWidth = 340.0;

/// Room for the robot, plus the bubble when it has something to say.
Size floatingSize(Zikray zikray, {required bool bubble}) {
  if (!bubble) return robotBox;
  if (!zikray.bubbleOpen) return Size(_bubbleWidth, 350 + robotBox.height);
  final body = TextPainter(
    text: TextSpan(
      text: zikray.moment.text,
      style: scripture.copyWith(fontSize: 16, height: 1.75),
    ),
    textDirection: TextDirection.rtl,
  )..layout(maxWidth: _bubbleWidth - 60);
  final height = (body.height + 150).clamp(180.0, 380.0);
  body.dispose();
  return Size(_bubbleWidth, height + robotBox.height);
}

/// The robot in its corner and, above it, the bubble.
class Floating extends StatelessWidget {
  const Floating({
    super.key,
    required this.zikray,
    required this.bubble,
    required this.onTap,
    required this.onOpenAdhkar,
    this.onHide,
  });
  final Zikray zikray;
  final bool bubble;
  final VoidCallback onTap;
  final ValueChanged<Period> onOpenAdhkar;
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (bubble)
          Flexible(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Bubble(
                zikray: zikray,
                onOpenAdhkar: onOpenAdhkar,
                onHide: onHide,
              ),
            ),
          ),
        Semantics(
          button: true,
          label: 'Zakkerni',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox.fromSize(
              size: robotBox,
              child: Center(
                child: Robot(
                  mood: zikray.busy ? Mood.idle : zikray.mood,
                  waving: zikray.busy && zikray.moment.alerts,
                  accent: gold,
                  size: 108,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
