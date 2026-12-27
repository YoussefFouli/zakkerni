import 'package:flutter/material.dart';

import '../adhkar.dart';
import '../diary.dart';
import '../listening.dart';
import '../mushaf.dart';
import '../prayers.dart';
import '../zikray.dart';
import 'duas_page.dart';
import 'stories_page.dart';
import 'hijri_page.dart';
import 'listen.dart';
import 'more_page.dart';
import 'palette.dart';
import 'qibla_page.dart';
import 'quran_page.dart';
import 'tasbih_page.dart';
import 'texts.dart';
import 'today.dart';

class Panel extends StatefulWidget {
  const Panel({
    super.key,
    required this.zikray,
    this.startOnAdhkar,
    this.onClose,
    this.compass,
    this.listening,
    this.onMosques,
    this.platformSettings = const [],
  });
  final Zikray zikray;
  final Period? startOnAdhkar;
  final VoidCallback? onClose;
  final Compass? compass;
  final Listening? listening;

  /// Opens a map. Null where there is none.
  final VoidCallback? onMosques;
  final List<Widget> platformSettings;

  @override
  State<Panel> createState() => _PanelState();
}

const _adhkarTab = 2;

class _PanelState extends State<Panel> {
  late var _tab = widget.startOnAdhkar == null ? 0 : _adhkarTab;
  More? _more;
  int? _page;
  late var _period = widget.startOnAdhkar ?? zikray.periodNow;

  Zikray get zikray => widget.zikray;
  Diary get diary => zikray.diary;
  ColorScheme get scheme => Theme.of(context).colorScheme;
  TextTheme get text => Theme.of(context).textTheme;

  void _openAfterPrayer() => setState(() {
    _tab = _adhkarTab;
    _period = Period.after;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: zikray,
    builder: (context, _) => Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (widget.onClose != null)
              Align(
                alignment: AlignmentDirectional.topEnd,
                child: IconButton(
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'إغلاق',
                ),
              ),
            Expanded(
              child: switch (_tab) {
                0 => TodayPage(zikray: zikray, onPrayed: _openAfterPrayer),
                1 => QuranPage(
                  key: ValueKey(_page),
                  zikray: zikray,
                  listening: widget.listening,
                  startPage: _page,
                ),
                _adhkarTab => _adhkar(),
                _ => _moreTab(),
              },
            ),
            if (widget.listening case final listening?)
              PlayerBar(listening: listening),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        height: 66,
        backgroundColor: scheme.surface,
        onDestinationSelected: (i) => setState(() {
          _tab = i;
          _more = null;
          _page = null;
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.mosque_outlined),
            selectedIcon: Icon(Icons.mosque),
            label: 'اليوم',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'القرآن',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'الأذكار',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'المزيد',
          ),
        ],
      ),
    ),
  );

  Widget _heading(String s) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      s,
      style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
  );

  // --- more
  Widget _moreTab() {
    final more = _more;
    if (more == null) {
      return MorePage(
        hidden: {
          if (widget.listening == null) More.radio,
          if (widget.onMosques == null) More.mosques,
        },
        onOpen: (m) =>
            m == More.mosques ? widget.onMosques!() : setState(() => _more = m),
      );
    }
    void close() => setState(() => _more = null);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => close(),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: close,
                icon: const BackButtonIcon(),
                tooltip: 'رجوع',
              ),
              Expanded(
                child: Text(
                  more.label,
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          Expanded(
            child: switch (more) {
              More.progress => _progress(),
              More.qibla => QiblaPage(
                city: diary.city,
                compass: widget.compass,
              ),
              More.tasbih => TasbihPage(
                key: ValueKey(dayKey(zikray.now)),
                diary: diary,
                day: dayKey(zikray.now),
              ),
              More.duas => const DuasPage(),
              More.radio => RadioPage(listening: widget.listening!),
              More.stories => StoriesPage(
                listening: widget.listening,
                onOpen: (page) => setState(() {
                  _more = null;
                  _tab = 1;
                  _page = page;
                }),
              ),
              More.hijri => HijriPage(zikray: zikray),
              // Opens the map instead of a page.
              More.mosques => const SizedBox(),
              More.names => const NamesPage(),
              More.settings => _settings(),
            },
          ),
        ],
      ),
    );
  }

  // --- adhkar
  Widget _adhkar() {
    final list = zikray.session(_period).$2;
    final left = list.where((z) => zikray.remaining(_period, z) > 0).length;
    final done =
        left == 0 ||
        (_period != Period.after &&
            diary.adhkarDone(
              zikray.companion.clock.current(zikray.now).day,
              _period,
            ));
    return CardPage([
      Wrap(
        spacing: 8,
        children: [
          for (final p in Period.values)
            ChoiceChip(
              label: Text(p.label),
              selected: p == _period,
              showCheckmark: false,
              onSelected: (_) => setState(() => _period = p),
            ),
        ],
      ),
      Text(
        done ? 'خلّصت أذكارك، ربنا يتقبل' : 'باقي $left من ${list.length}',
        style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      for (final z in list) _zikrCard(z),
    ]);
  }

  Widget _zikrCard(Zikr z) {
    final left = zikray.remaining(_period, z);
    return Semantics(
      button: true,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: left == 0 ? null : () => zikray.count(_period, z),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  z.text,
                  style: text.titleMedium
                      ?.merge(scripture)
                      .copyWith(
                        height: 1.95,
                        color: left == 0 ? scheme.onSurfaceVariant : null,
                      ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: 1 - left / z.count,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(6),
                        backgroundColor: scheme.primary.withValues(alpha: .16),
                      ),
                    ),
                    const SizedBox(width: 12),
                    left == 0
                        ? Icon(Icons.check_circle, color: scheme.primary)
                        : Text(
                            '$left',
                            style: text.titleMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- progress
  Widget _progress() {
    final week = zikray.week;
    final counted = [
      for (final d in week)
        for (final s in d)
          if (diary.counts(s, zikray.now)) s,
    ];
    final prayed = counted.where((s) => diary.mark(s) != Mark.none).length;
    final pages = diary.pages(zikray.wirdDay);
    return CardPage([
      _heading('آخر سبع أيام'),
      Text(
        'صليت $prayed من ${counted.length}. لو قضيت صلاة فاتتك، اضغط على مكانها.',
        style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Table(
            columnWidths: const {0: FlexColumnWidth(1.7)},
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                children: [
                  const SizedBox(),
                  for (final p in Prayer.values)
                    Text(
                      p.label,
                      textAlign: TextAlign.center,
                      style: text.labelMedium,
                    ),
                ],
              ),
              for (final d in week)
                TableRow(
                  children: [
                    Text(weekdays[d.first.at.weekday - 1]),
                    for (final s in d) _weekCell(s),
                  ],
                ),
            ],
          ),
        ),
      ),
      _heading('ورد القرآن'),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '$pages من ${diary.targetPages} صفحات النهارده',
                  style: text.titleMedium,
                ),
              ),
              IconButton(
                onPressed: pages == 0 ? null : () => zikray.addPages(-1),
                icon: const Icon(Icons.remove_rounded),
                tooltip: 'صفحة أقل',
              ),
              IconButton.filled(
                onPressed: () => zikray.addPages(1),
                icon: const Icon(Icons.add_rounded),
                tooltip: 'صفحة زيادة',
              ),
            ],
          ),
        ),
      ),
    ]);
  }

  Widget _weekCell(Slot s) {
    final mark = diary.mark(s);
    final counts = diary.counts(s, zikray.now);
    final (icon, hint) = switch (mark) {
      Mark.onTime => (Icons.check_circle, 'في وقتها'),
      Mark.late => (Icons.check_circle_outline, 'قضاء'),
      Mark.none when counts => (Icons.circle_outlined, 'لسه'),
      Mark.none => (Icons.remove, 'غير محسوبة'),
    };
    return IconButton(
      onPressed: !counts
          ? null
          : () => mark == Mark.none
                ? diary.setPrayed(s, zikray.now)
                : diary.clearPrayed(s),
      icon: Icon(icon, size: 22),
      color: mark == Mark.none ? scheme.onSurfaceVariant : scheme.primary,
      tooltip: '${s.prayer.label}: $hint',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minHeight: 44),
    );
  }

  // --- settings
  Widget _settings() => CardPage([
    _choice('المدينة', diary.city.name, {
      for (final c in cities) c.name: c.name,
    }, 'set.city'),
    _choice('التنبيه قبل الأذان', diary.preMinutes, {
      for (final m in const [5, 10, 15, 20]) m: '$m دقيقة',
    }, 'set.pre'),
    _choice('ذكر كل', diary.zikrMinutes, {
      0: 'متوقف',
      for (final m in const [5, 10, 15, 20, 30, 60]) m: '$m دقيقة',
    }, 'set.zikr'),
    _choice('ورد القرآن اليومي', diary.targetPages, {
      0: 'متوقف',
      for (final p in {1, 2, 4, 10, 20, diary.targetPages}.toList()..sort())
        if (p > 0) p: '$p (ختمة في ${(mushafPages / p).ceil()} يوم)',
    }, 'set.pages'),
    _choice('التاريخ الهجري', diary.hijriShift, const {
      -1: 'ناقص يوم',
      0: 'أم القرى',
      1: 'زايد يوم',
    }, 'set.hijri'),
    Card(
      child: SwitchListTile(
        title: const Text('الصوت'),
        subtitle: const Text('بيسكت لوحده في المكالمات والاجتماعات'),
        value: diary.sound,
        onChanged: (v) {
          diary.put('set.sound', v ? '1' : '0');
          if (!v) zikray.speaker.stop();
        },
      ),
    ),
    _toggle(
      'فكّرني بصيام السنة',
      'ليلة الاثنين والخميس والأيام البيض',
      'set.fast',
      diary.fasting,
    ),
    _toggle(
      'فكّرني بقيام الليل',
      'أول التلت الأخير من الليل',
      'set.qiyam',
      diary.qiyam,
    ),
    ...widget.platformSettings,
  ]);

  Widget _toggle(String title, String hint, String key, bool on) => Card(
    child: SwitchListTile(
      title: Text(title),
      subtitle: Text(hint),
      value: on,
      onChanged: (v) => diary.put(key, v ? '1' : '0'),
    ),
  );

  Widget _choice<T>(
    String label,
    T value,
    Map<T, String> options,
    String key,
  ) => Card(
    child: ListTile(
      title: Text(label),
      subtitle: DropdownButton<T>(
        value: value,
        isExpanded: true,
        underline: const SizedBox(),
        borderRadius: BorderRadius.circular(16),
        items: [
          for (final o in options.entries)
            DropdownMenuItem(value: o.key, child: Text(o.value)),
        ],
        onChanged: (v) => diary.put(key, '$v'),
      ),
    ),
  );
}
