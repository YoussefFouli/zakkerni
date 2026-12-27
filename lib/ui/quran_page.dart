import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../listening.dart';
import '../mushaf.dart';
import '../zikray.dart';
import 'listen.dart';
import 'palette.dart';
import 'texts.dart';

/// The list of surahs and the khatma, or the mushaf once a page is opened.
class QuranPage extends StatefulWidget {
  const QuranPage({
    super.key,
    required this.zikray,
    this.listening,
    this.startPage,
  });
  final Zikray zikray;

  /// Null where nothing can be played.
  final Listening? listening;
  final int? startPage;

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  late int? _open = widget.startPage;
  var _query = '';

  Zikray get zikray => widget.zikray;

  @override
  Widget build(BuildContext context) {
    final open = _open;
    if (open == null) return _index(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => setState(() => _open = null),
      child: Mushaf(
        zikray: zikray,
        listening: widget.listening,
        startPage: open,
        onClose: () => setState(() => _open = null),
      ),
    );
  }

  Widget _index(BuildContext context) {
    final found = findSurahs(_query);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      itemCount: found.length + 3,
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: switch (i) {
          0 => _khatma(),
          1 => _reciter(context),
          2 => SearchBox(
            hint: 'دوّر على سورة',
            onChanged: (q) => setState(() => _query = q),
          ),
          _ => _surah(context, found[i - 3]),
        },
      ),
    );
  }

  Widget _khatma() {
    final diary = zikray.diary;
    final page = diary.mushafPage;
    final days = zikray.khatmaDays;
    return PatternCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ختمتك',
            style: TextStyle(color: gold, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'صفحة $page من $mushafPages، سورة ${surahName(partsOf(page).first.surah)}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          Text(
            [
              if (days != null)
                'هتختم ${daysText(days)} بمعدل ${diary.targetPages} صفحة في اليوم',
              if (diary.khatmas > 0) 'ختمت ${diary.khatmas} قبل كده',
            ].join('. '),
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: (page - 1) / mushafPages,
            minHeight: 6,
            color: gold,
            backgroundColor: Colors.white24,
            borderRadius: BorderRadius.circular(6),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => setState(() => _open = page),
            style: FilledButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: deepGreen,
            ),
            child: Text(page == 1 ? 'ابدأ القراءة' : 'كمّل القراءة'),
          ),
          TextButton(
            onPressed: _plan,
            style: TextButton.styleFrom(foregroundColor: gold),
            child: const Text('حدد هتختم في كام يوم'),
          ),
        ],
      ),
    );
  }

  Future<void> _plan() async {
    final days = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('أختم في'),
        children: [
          for (final d in const [7, 10, 15, 30, 60, 90, 180])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, d),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Text('$d يوم، ${zikray.pagesToFinishIn(d)} صفحة في اليوم'),
            ),
        ],
      ),
    );
    if (days == null) return;
    zikray.diary.put('set.pages', '${zikray.pagesToFinishIn(days)}');
  }

  Widget _reciter(BuildContext context) {
    final listening = widget.listening;
    if (listening == null) return const SizedBox();
    return ListenableBuilder(
      listenable: listening,
      builder: (context, _) => Card(
        child: ListTile(
          leading: const Icon(Icons.headphones_outlined),
          title: Text(listening.reciter.label),
          subtitle: const Text('القارئ، اضغط تغيّره'),
          trailing: const Icon(Icons.unfold_more_rounded),
          onTap: () => chooseReciter(context, listening),
        ),
      ),
    );
  }

  Widget _surah(BuildContext context, int surah) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        onTap: () => setState(() => _open = pageOf(surah, 1)),
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
          child: Text('$surah'),
        ),
        title: Text(
          surahName(surah),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${isMakki(surah) ? 'مكية' : 'مدنية'}، آياتها ${verseCount(surah)}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('ص ${pageOf(surah, 1)}'),
            if (widget.listening case final listening?)
              IconButton(
                onPressed: () => listening.recite(surah),
                icon: const Icon(Icons.play_circle_outline_rounded),
                tooltip: 'اسمع سورة ${surahName(surah)}',
              ),
          ],
        ),
      ),
    );
  }
}

/// The mushaf page by page, as in the Madinah print.
class Mushaf extends StatefulWidget {
  const Mushaf({
    super.key,
    required this.zikray,
    this.listening,
    required this.startPage,
    required this.onClose,
  });
  final Zikray zikray;
  final Listening? listening;
  final int startPage;
  final VoidCallback onClose;

  @override
  State<Mushaf> createState() => _MushafState();
}

class _MushafState extends State<Mushaf> {
  late final _pages = PageController(initialPage: widget.startPage - 1);
  late var _page = widget.startPage;
  int? _recited;

  @override
  void initState() {
    super.initState();
    widget.listening?.addListener(_follow);
  }

  /// Turns the page with the recitation, unless the reader went elsewhere.
  void _follow() {
    final (surah, verse) = (widget.listening!.surah, widget.listening!.verse);
    if (surah == null || verse == null) return;
    final page = pageOf(surah, verse);
    if (_recited == _page && page != _page) {
      _pages.animateToPage(
        page - 1,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
    _recited = page;
  }

  void _listen() {
    final first = partsOf(_page).first;
    widget.listening!.recite(first.surah, verse: first.from);
  }

  @override
  void dispose() {
    widget.listening?.removeListener(_follow);
    _pages.dispose();
    super.dispose();
  }

  void _read() {
    widget.zikray.readPage(_page);
    if (_page == mushafPages) {
      widget.onClose();
      return;
    }
    _pages.nextPage(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  Widget _bookmark() => ListenableBuilder(
    listenable: widget.zikray.diary,
    builder: (context, _) {
      final here = widget.zikray.diary.mushafPage == _page;
      return IconButton(
        onPressed: here ? null : () => widget.zikray.diary.setMushafPage(_page),
        icon: Icon(here ? Icons.bookmark : Icons.bookmark_border),
        disabledColor: Theme.of(context).colorScheme.tertiary,
        tooltip: here ? 'ختمتك واقفة هنا' : 'كمّل الختمة من هنا',
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: widget.onClose,
              icon: const BackButtonIcon(),
              tooltip: 'رجوع للسور',
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    partsOf(_page).map((p) => surahName(p.surah)).join('، '),
                    style: text.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'جزء ${juzOf(_page)}، صفحة $_page',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            if (widget.listening != null)
              IconButton(
                onPressed: _listen,
                icon: const Icon(Icons.play_circle_outline_rounded),
                tooltip: 'اسمع الصفحة',
              ),
            _bookmark(),
          ],
        ),
        Expanded(
          child: PageView.builder(
            controller: _pages,
            itemCount: mushafPages,
            onPageChanged: (i) => setState(() => _page = i + 1),
            itemBuilder: (_, i) =>
                _MushafPage(i + 1, listening: widget.listening),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: FilledButton.icon(
            onPressed: _read,
            icon: const Icon(Icons.check_rounded),
            label: const Text('قريت الصفحة'),
            style: FilledButton.styleFrom(minimumSize: const Size(220, 46)),
          ),
        ),
      ],
    );
  }
}

class _MushafPage extends StatefulWidget {
  const _MushafPage(this.page, {this.listening});
  final int page;
  final Listening? listening;

  @override
  State<_MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<_MushafPage> {
  late final _taps = {
    if (widget.listening case final listening?)
      for (final p in partsOf(widget.page))
        for (var v = p.from; v <= p.to; v++)
          (p.surah, v): TapGestureRecognizer()
            ..onTap = () => showVerse(context, listening, p.surah, v),
  };

  @override
  void dispose() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.listening == null
      ? _page(context, null)
      : ListenableBuilder(
          listenable: widget.listening!,
          builder: (context, _) => _page(context, (
            widget.listening!.surah,
            widget.listening!.verse,
          )),
        );

  Widget _page(BuildContext context, (int?, int?)? recited) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in partsOf(widget.page)) ...[
            if (p.from == 1) ...[
              const SizedBox(height: 8),
              PatternCard(
                child: Text(
                  'سورة ${surahName(p.surah)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: gold,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (opensWithBasmala(p.surah))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    basmala,
                    textAlign: TextAlign.center,
                    style: scripture.copyWith(fontSize: 21, height: 1.9),
                  ),
                ),
            ],
            Text.rich(
              TextSpan(
                children: [
                  for (var v = p.from; v <= p.to; v++) ...[
                    TextSpan(
                      text: verseWithNumber(p.surah, v).$1,
                      recognizer: _taps[(p.surah, v)],
                      style: recited == (p.surah, v)
                          ? TextStyle(backgroundColor: scheme.primaryContainer)
                          : null,
                    ),
                    TextSpan(
                      text: verseWithNumber(p.surah, v).$2,
                      style: TextStyle(color: scheme.tertiary, fontSize: 18),
                    ),
                    const TextSpan(text: ' '),
                  ],
                ],
              ),
              textAlign: TextAlign.justify,
              style: scripture.copyWith(fontSize: 22, height: 2.1),
            ),
          ],
        ],
      ),
    );
  }
}
