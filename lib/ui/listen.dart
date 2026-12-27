import 'package:flutter/material.dart';

import '../listening.dart';
import '../mushaf.dart';
import '../reciters.dart';
import 'online_view.dart';
import 'palette.dart';

/// What is being recited, above the tabs of every page.
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, required this.listening});
  final Listening listening;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: listening,
    builder: (context, _) {
      final now = listening.now;
      if (now == null && !listening.preparing && !listening.failed) {
        return const SizedBox();
      }
      final scheme = Theme.of(context).colorScheme;
      final playing = now?.playing ?? false;
      final waiting = listening.preparing || (now?.loading ?? false);
      return Material(
        color: scheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      now?.title ?? 'التلاوة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      listening.failed
                          ? 'ما اشتغلش. اتأكد من النت.'
                          : now?.artist ?? listening.reciter.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              // Playback runs left to right in every language.
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    if (listening.surah != null)
                      IconButton(
                        onPressed: listening.previous,
                        icon: const Icon(Icons.skip_previous_rounded),
                        tooltip: 'السورة اللي قبلها',
                      ),
                    if (waiting && !listening.failed)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        ),
                      )
                    else if (now != null)
                      IconButton(
                        onPressed: listening.toggle,
                        icon: Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        tooltip: playing ? 'وقّف' : 'شغّل',
                      ),
                    if (listening.surah != null)
                      IconButton(
                        onPressed: listening.next,
                        icon: const Icon(Icons.skip_next_rounded),
                        tooltip: 'السورة اللي بعدها',
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: listening.stop,
                icon: const Icon(Icons.close_rounded),
                tooltip: 'اقفل التلاوة',
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> chooseReciter(BuildContext context, Listening listening) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .85,
        child: _Reciters(listening: listening),
      ),
    );

class _Reciters extends StatefulWidget {
  const _Reciters({required this.listening});
  final Listening listening;

  @override
  State<_Reciters> createState() => _RecitersState();
}

class _RecitersState extends State<_Reciters> {
  var _query = '';

  Widget _tile(Reciter r) {
    final chosen = r.id == widget.listening.reciter.id;
    final part = r.surahs != null && r.surahs!.length < surahCount;
    return ListTile(
      title: Text(r.name),
      subtitle: r.style.isEmpty && !part
          ? null
          : Text(
              [
                if (r.style.isNotEmpty) r.style,
                if (part) '${r.surahs!.length} سورة',
              ].join('، '),
            ),
      trailing: chosen ? const Icon(Icons.check_rounded) : null,
      selected: chosen,
      onTap: () {
        widget.listening.choose(r);
        Navigator.pop(context);
      },
    );
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  List<Reciter> _matching(List<Reciter> all) => [
    for (final r in all)
      if (hasWords(r.name, _query)) r,
  ];

  @override
  Widget build(BuildContext context) {
    final near = _matching(quranComReciters);
    return ListView(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SearchBox(
            hint: 'دوّر على قارئ',
            onChanged: (q) => setState(() => _query = q),
          ),
        ),
        if (near.isNotEmpty) _title('بتظليل الآية وهي بتتقري'),
        for (final r in near) _tile(r),
        _title('قرّاء تانيين'),
        OnlineView(
          load: widget.listening.source.moreReciters,
          builder: (context, all) => Column(
            // shortcut: builds a couple of hundred tiles at once, use slivers
            // if the list ever stutters.
            children: [for (final r in _matching(all)) _tile(r)],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            audioCredit,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

const audioCredit =
    'التلاوات من Quran Foundation (quran.com) وmp3quran.net، والراديو من mp3quran.net. التفسير الميسر من مجمع الملك فهد، عن طريق quran.com.';

class RadioPage extends StatefulWidget {
  const RadioPage({super.key, required this.listening});
  final Listening listening;

  @override
  State<RadioPage> createState() => _RadioPageState();
}

class _RadioPageState extends State<RadioPage> {
  var _query = '';

  @override
  Widget build(BuildContext context) => OnlineView(
    load: widget.listening.source.stations,
    builder: (context, all) {
      final found = [
        for (final s in all)
          if (hasWords(s.name, _query)) s,
      ];
      return ListenableBuilder(
        listenable: widget.listening,
        builder: (context, _) => ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          itemCount: found.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SearchBox(
                  hint: 'دوّر على إذاعة',
                  onChanged: (q) => setState(() => _query = q),
                ),
              );
            }
            final s = found[i - 1];
            final on = widget.listening.now?.id == s.url;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  leading: Icon(on ? Icons.graphic_eq_rounded : Icons.radio),
                  title: Text(s.name),
                  selected: on,
                  onTap: () => widget.listening.tuneTo(s),
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

/// A verse with its meaning, and a way to hear it.
Future<void> showVerse(
  BuildContext context,
  Listening listening,
  int surah,
  int number,
) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .75,
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            verse(surah, number),
            style: scripture.copyWith(fontSize: 21, height: 1.9),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              listening.recite(surah, verse: number);
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              listening.reciter.hasVerseTimes || number == 1
                  ? 'اسمع من الآية دي'
                  : 'اسمع السورة من أولها',
            ),
          ),
          Text(
            'التفسير الميسر',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          OnlineView(
            load: () => listening.source.tafsir(surah, number),
            builder: (context, text) =>
                Text(text, style: const TextStyle(fontSize: 16, height: 1.8)),
          ),
        ],
      ),
    ),
  ),
);
