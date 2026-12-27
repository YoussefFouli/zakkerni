import 'package:flutter/material.dart';

import '../adhkar.dart';
import 'palette.dart';

/// Duas by what is going on.
class DuasPage extends StatelessWidget {
  const DuasPage({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: DefaultAssetBundle.of(context).loadString('assets/adhkar/duas.txt'),
    builder: (context, file) => CardPage([
      for (final group in parseDuas(file.data ?? ''))
        _Fold(
          title: group.title,
          children: [
            for (final dua in group.duas)
              Text(
                dua.text,
                style: scripture.copyWith(fontSize: 18, height: 1.95),
              ),
          ],
        ),
    ]),
  );
}

class _Fold extends StatelessWidget {
  const _Fold({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      shape: const Border(),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const Divider(height: 24),
          child,
        ],
      ],
    ),
  );
}
