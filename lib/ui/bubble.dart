import 'package:flutter/material.dart';

import '../adhkar.dart';
import '../companion.dart';
import '../prayers.dart';
import '../zikray.dart';
import 'palette.dart';
import 'texts.dart';

/// What the robot says, with the one button that answers it.
class Bubble extends StatelessWidget {
  const Bubble({
    super.key,
    required this.zikray,
    required this.onOpenAdhkar,
    this.onHide,
  });
  final Zikray zikray;
  final ValueChanged<Period> onOpenAdhkar;
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final m = zikray.moment;
    final thanked = zikray.justPrayed != null;
    // Opened by a tap, not by an alert.
    final asked = !zikray.bubbleOpen;
    final clock = zikray.companion.clock;
    final next = clock.next(zikray.now);
    final title = thanked
        ? 'تقبّل الله'
        : asked
        ? 'الصلاة الجاية ${next.prayer.label}'
        : m.title;
    final body = thanked
        ? 'ما تنساش أذكار بعد الصلاة'
        : asked
        ? 'باقي ${leftText(next.at.difference(zikray.now))}'
        : m.text;
    final (label, action) = thanked
        ? ('الأذكار', () => onOpenAdhkar(Period.after))
        : switch (m.ask) {
            Ask.prayed => ('صليت', () => zikray.prayed(m.slot!)),
            Ask.kahf => ('قرأتها', zikray.readKahf),
            Ask.pages => ('قريت صفحة', () => zikray.addPages(1)),
            Ask.tarawih => (
              'صليت',
              () => zikray.prayedSunnah([Sunnah.tarawih]),
            ),
            Ask.witr => (
              'صليت',
              () => zikray.prayedSunnah([Sunnah.shaf, Sunnah.witr]),
            ),
            Ask.none => ('', null),
          };
    return Semantics(
      liveRegion: true,
      child: Material(
        color: scheme.surface,
        elevation: 3,
        shadowColor: Colors.black45,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: scheme.primary.withValues(alpha: .25)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 8, 8, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onHide ?? zikray.dismiss,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    tooltip: 'إخفاء',
                  ),
                ],
              ),
              if (body.isNotEmpty)
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          body,
                          style: text.bodyLarge
                              ?.merge(asked ? null : scripture)
                              .copyWith(height: 1.75),
                        ),
                        if (asked)
                          for (final s in clock.day(zikray.now))
                            _time(context, s, isNext: s.at == next.at),
                      ],
                    ),
                  ),
                ),
              if (action != null || asked)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      if (action != null)
                        FilledButton(onPressed: action, child: Text(label)),
                      if (asked)
                        FilledButton.tonal(
                          onPressed: () => onOpenAdhkar(zikray.periodNow),
                          child: const Text('الأذكار'),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _time(BuildContext context, Slot s, {required bool isNext}) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyLarge?.copyWith(
      fontWeight: isNext ? FontWeight.w700 : null,
      color: isNext ? theme.colorScheme.primary : null,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(s.prayer.label, style: style),
          Text(clockText(s.at), style: style),
        ],
      ),
    );
  }
}
