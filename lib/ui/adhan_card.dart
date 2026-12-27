import 'package:flutter/material.dart';

import '../diary.dart';
import '../prayers.dart';

/// Everything about the adhan: whether, when, and how it sounds.
class AdhanCard extends StatelessWidget {
  const AdhanCard({
    super.key,
    required this.diary,
    required this.onTry,
    required this.onStop,
    required this.onAppSettings,
  });
  final Diary diary;
  final ValueChanged<Prayer> onTry;
  final VoidCallback onStop;
  final VoidCallback onAppSettings;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: diary,
    builder: (context, _) => Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            title: const Text('الأذان'),
            subtitle: const Text('في معاد كل صلاة، بمستوى صوت المنبّه'),
            value: diary.adhan,
            onChanged: (v) => diary.put('set.adhan', v ? '1' : '0'),
          ),
          if (diary.adhan)
            SwitchListTile(
              title: const Text('حتى لو الموبايل صامت'),
              subtitle: const Text('في المكالمات بيسكت دايمًا'),
              value: diary.adhanOnSilent,
              onChanged: (v) => diary.put('set.adhanSilent', v ? '1' : '0'),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final p in Prayer.values)
                  ActionChip(
                    avatar: const Icon(Icons.volume_up_outlined),
                    label: Text(p.label),
                    tooltip: 'اسمع أذان ${p.label}',
                    onPressed: () => onTry(p),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.stop),
                  label: const Text('وقّف'),
                  onPressed: onStop,
                ),
              ],
            ),
          ),
          ListTile(
            title: const Text('الأذان بيتأخر أو ما بيأذنش؟'),
            subtitle: const Text(
              'افتح إعدادات التطبيق، واسمحله يشتغل في الخلفية من البطارية',
            ),
            trailing: const Icon(Icons.open_in_new),
            onTap: onAppSettings,
          ),
        ],
      ),
    ),
  );
}
