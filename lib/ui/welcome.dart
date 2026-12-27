import 'package:flutter/material.dart';

import '../cloud.dart';
import '../companion.dart';
import 'cloud_card.dart';
import 'palette.dart';
import 'robot.dart';

/// The first screens: signing in, which can wait, then letting the robot out.
class Welcome extends StatefulWidget {
  const Welcome({super.key, required this.cloud, required this.onDone});

  /// Null when Firebase could not start.
  final Cloud? cloud;

  /// Told whether the robot may show over other apps.
  final ValueChanged<bool> onDone;

  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  late var _signIn = widget.cloud != null && widget.cloud!.email == null;

  Future<void> _google() async {
    final cloud = widget.cloud!;
    await cloud.signIn();
    if (mounted && cloud.email != null) setState(() => _signIn = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                const Center(
                  child: Robot(
                    mood: Mood.happy,
                    accent: gold,
                    waving: true,
                    size: 150,
                  ),
                ),
                ..._signIn ? _signInStep(context) : _robotStep(context),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> _step(String title, String body) => [
    Text(
      title,
      textAlign: TextAlign.center,
      style: Theme.of(
        context,
      ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
    ),
    Text(body, textAlign: TextAlign.center),
  ];

  List<Widget> _signInStep(BuildContext context) => [
    ..._step('أهلًا بيك في Zakkerni', cloudPitch),
    ListenableBuilder(
      listenable: widget.cloud!,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (widget.cloud!.working) const LinearProgressIndicator(),
          if (widget.cloud!.failed)
            Text(
              cloudFailed,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton.icon(
            onPressed: widget.cloud!.working ? null : _google,
            icon: const Icon(Icons.login),
            label: const Text('الدخول بحساب Google'),
          ),
          TextButton(
            onPressed: widget.cloud!.working
                ? null
                : () => setState(() => _signIn = false),
            child: const Text('كمّل من غير حساب'),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _robotStep(BuildContext context) => [
    ..._step(
      'خلّي الروبوت معاك',
      'بيطلعلك فوق أي تطبيق بذكر أو تنبيه للصلاة. محتاج إذن الظهور فوق التطبيقات: هتفتحلك الإعدادات، اختار Zakkerni وفعّله وارجع.',
    ),
    FilledButton(
      onPressed: () => widget.onDone(true),
      child: const Text('فعّل الروبوت'),
    ),
    TextButton(
      onPressed: () => widget.onDone(false),
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.tertiary,
      ),
      child: const Text('مش دلوقتي'),
    ),
  ];
}
