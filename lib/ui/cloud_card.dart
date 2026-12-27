import 'package:flutter/material.dart';

import '../cloud.dart';
import 'texts.dart';

const cloudFailed = 'ما تمش. اتأكد من النت وجرب تاني.';
const cloudPitch =
    'سجّل دخول عشان صلواتك وأورادك وإعداداتك تتحفظ وترجعلك على أي موبايل. من غير دخول، بتفضل على الموبايل ده بس.';

class CloudCard extends StatelessWidget {
  const CloudCard({super.key, required this.cloud});
  final Cloud cloud;

  Future<void> _erase(BuildContext context) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تمسح النسخة الاحتياطية؟'),
        content: const Text(
          'هتتمسح من السحابة هي وحسابك في Zakkerni، ومش هترجع. اللي على الموبايل ده هيفضل.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لأ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (sure ?? false) await cloud.erase();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: cloud,
    builder: (context, _) {
      final text = Theme.of(context).textTheme;
      final scheme = Theme.of(context).colorScheme;
      final (email, at) = (cloud.email, cloud.savedAt);
      final busy = cloud.working;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Text('حسابك', style: text.titleMedium),
              Text(
                email == null
                    ? cloudPitch
                    : [
                        email,
                        if (at != null)
                          'آخر نسخة: ${dateText(at)}، ${clockText(at)}',
                      ].join('\n'),
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              if (cloud.failed)
                Text(
                  cloudFailed,
                  style: text.bodyMedium?.copyWith(color: scheme.error),
                ),
              Wrap(
                spacing: 8,
                children: email == null
                    ? [
                        FilledButton.icon(
                          onPressed: busy ? null : cloud.signIn,
                          icon: const Icon(Icons.login),
                          label: const Text('الدخول بحساب Google'),
                        ),
                      ]
                    : [
                        FilledButton(
                          onPressed: busy ? null : cloud.backUp,
                          child: const Text('انسخ دلوقتي'),
                        ),
                        TextButton(
                          onPressed: busy ? null : cloud.signOut,
                          child: const Text('خروج'),
                        ),
                        TextButton(
                          onPressed: busy ? null : () => _erase(context),
                          child: const Text('امسح النسخة'),
                        ),
                      ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
