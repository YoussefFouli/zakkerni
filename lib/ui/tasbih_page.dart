import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../diary.dart';
import 'palette.dart';

const _phrases = [
  'سبحان الله',
  'الحمد لله',
  'الله أكبر',
  'لا إله إلا الله',
  'أستغفر الله',
  'لا حول ولا قوة إلا بالله',
  'اللهم صلِّ على محمد',
];

const roundOf = 33;

class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key, required this.diary, required this.day});
  final Diary diary;
  final String day;

  @override
  State<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends State<TasbihPage> {
  var _phrase = _phrases.first;
  var _count = 0;
  late var _today = widget.diary.tasbih(widget.day);
  Timer? _save;

  void _tap() {
    setState(() {
      _count++;
      _today++;
    });
    if (_count % roundOf == 0) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.lightImpact();
    }
    // Not on every tap, each save writes the whole diary.
    _save?.cancel();
    _save = Timer(const Duration(seconds: 1), _store);
  }

  void _store() => widget.diary.setTasbih(widget.day, _today);

  @override
  void dispose() {
    if (_save?.isActive ?? false) {
      _save!.cancel();
      // The diary tells its listeners, which cannot rebuild during a dispose.
      scheduleMicrotask(_store);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return CardPage([
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final p in _phrases)
            ChoiceChip(
              label: Text(p),
              selected: p == _phrase,
              onSelected: (_) => setState(() {
                _phrase = p;
                _count = 0;
              }),
            ),
        ],
      ),
      Center(
        child: Semantics(
          button: true,
          label: '$_phrase، $_count',
          excludeSemantics: true,
          onTap: _tap,
          child: GestureDetector(
            onTap: _tap,
            child: SizedBox.square(
              dimension: 260,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: _count == 0
                        ? 0
                        : ((_count - 1) % roundOf + 1) / roundOf,
                    strokeWidth: 10,
                    color: gold,
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.primaryContainer,
                  ),
                  Container(
                    margin: const EdgeInsets.all(18),
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: deepGreen,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_count',
                          style: const TextStyle(
                            color: gold,
                            fontSize: 56,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _phrase,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      Text(
        'تسبيحات النهارده: $_today',
        textAlign: TextAlign.center,
        style: muted,
      ),
      Center(
        child: TextButton.icon(
          onPressed: _count == 0 ? null : () => setState(() => _count = 0),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('ابدأ من الأول'),
        ),
      ),
    ]);
  }
}
