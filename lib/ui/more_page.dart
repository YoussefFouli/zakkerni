import 'package:flutter/material.dart';

import '../mushaf.dart';
import '../names.dart';
import 'palette.dart';

enum More {
  progress('متابعة الصلاة', Icons.calendar_view_week_outlined),
  qibla('القبلة', Icons.explore_outlined),
  tasbih('السبحة', Icons.touch_app_outlined),
  duas('أدعية', Icons.volunteer_activism_outlined),
  radio('راديو القرآن', Icons.radio_outlined),
  stories('قصص الأنبياء', Icons.auto_stories_outlined),
  hijri('الهجري ورمضان', Icons.nightlight_outlined),
  mosques('مساجد قريبة', Icons.location_on_outlined),
  names('أسماء الله الحسنى', Icons.auto_awesome_outlined),
  settings('الإعدادات', Icons.tune_outlined);

  const More(this.label, this.icon);
  final String label;
  final IconData icon;
}

class MorePage extends StatelessWidget {
  const MorePage({super.key, required this.onOpen, this.hidden = const {}});
  final ValueChanged<More> onOpen;

  /// What this device cannot do.
  final Set<More> hidden;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GridView.extent(
      padding: const EdgeInsets.all(16),
      maxCrossAxisExtent: 220,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.25,
      children: [
        for (final m in More.values.where((m) => !hidden.contains(m)))
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onOpen(m),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(m.icon, color: scheme.primary),
                    ),
                    Flexible(
                      child: Text(
                        m.label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class NamesPage extends StatefulWidget {
  const NamesPage({super.key});

  @override
  State<NamesPage> createState() => _NamesPageState();
}

class _NamesPageState extends State<NamesPage> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final (i, (name, meaning)) in names.indexed)
        if (hasWords('$name $meaning', _query)) (i + 1, name, meaning),
    ];
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      itemCount: found.length + 1,
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: i == 0
            ? SearchBox(
                hint: 'دوّر على اسم أو معنى',
                onChanged: (q) => setState(() => _query = q),
              )
            : Card(
                child: ListTile(
                  leading: Text('${found[i - 1].$1}'),
                  title: Text(
                    found[i - 1].$2,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.tertiary,
                    ),
                  ),
                  subtitle: Text(found[i - 1].$3),
                ),
              ),
      ),
    );
  }
}
