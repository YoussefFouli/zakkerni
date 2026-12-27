import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../listening.dart';
import '../mushaf.dart';
import '../reciters.dart';
import '../stories.dart';
import 'listen.dart';
import 'online_view.dart';
import 'palette.dart';

/// The prophets, each with what Ibn Kathir and the Quran tell.
class StoriesPage extends StatelessWidget {
  const StoriesPage({super.key, required this.onOpen, this.listening});

  /// Opens the mushaf at a page.
  final ValueChanged<int> onOpen;
  final Listening? listening;

  @override
  Widget build(BuildContext context) => CardPage([
    for (final (i, story) in stories.indexed)
      _Row(
        story.prophet,
        icon: Icons.chevron_right,
        onTap: () => _open(context, _StoryPage(i, listening, onOpen)),
      ),
  ]);
}

void _open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

class _Row extends StatelessWidget {
  const _Row(this.title, {this.subtitle, required this.icon, this.onTap});
  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Icon(icon),
      onTap: onTap,
    ),
  );
}

class _StoryPage extends StatelessWidget {
  const _StoryPage(this.index, this.listening, this.onOpen);
  final int index;
  final Listening? listening;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final story = stories[index];
    final heading = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(story.prophet)),
      body: FutureBuilder(
        future: DefaultAssetBundle.of(
          context,
        ).loadString('assets/stories/$index.txt'),
        builder: (context, file) => CardPage([
          Text('القصة، من كتب ابن كثير', style: heading),
          for (final chapter in parseStory(file.data ?? ''))
            _Row(
              chapter.title,
              icon: Icons.auto_stories_outlined,
              onTap: () => _open(context, _ChapterPage(chapter, listening)),
            ),
          Text('آيات القصة وتفسيرها', style: heading),
          for (final p in story.passages)
            _Row(
              'سورة ${surahName(p.surah)}',
              subtitle: p.from == p.to
                  ? 'الآية ${p.from}'
                  : 'من الآية ${p.from} لحد ${p.to}',
              icon: Icons.menu_book_outlined,
              onTap: () => _open(context, _PassagePage(p, listening, onOpen)),
            ),
        ]),
      ),
    );
  }
}

/// A chapter of the book. A verse in it opens with its tafsir.
class _ChapterPage extends StatelessWidget {
  const _ChapterPage(this.chapter, this.listening);
  final Chapter chapter;
  final Listening? listening;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(chapter.title)),
    body: ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      itemCount: chapter.paragraphs.length,
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: _Paragraph(chapter.paragraphs[i], listening),
      ),
    ),
  );
}

class _Paragraph extends StatefulWidget {
  const _Paragraph(this.pieces, this.listening);
  final List<Piece> pieces;
  final Listening? listening;

  @override
  State<_Paragraph> createState() => _ParagraphState();
}

class _ParagraphState extends State<_Paragraph> {
  late final _taps = [
    for (final p in widget.pieces)
      if (widget.listening case final listening? when p.surah != null)
        TapGestureRecognizer()
          ..onTap = () => showVerse(context, listening, p.surah!, p.verse!)
      else
        null,
  ];

  @override
  void dispose() {
    for (final tap in _taps) {
      tap?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quoted = scripture.copyWith(
      color: Theme.of(context).colorScheme.primary,
      fontSize: 19,
    );
    bool isVerse(int i) =>
        i >= 0 && i < widget.pieces.length && widget.pieces[i].surah != null;
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 17, height: 1.9),
        children: [
          for (final (i, p) in widget.pieces.indexed)
            if (p.surah == null)
              TextSpan(text: p.text)
            else
              TextSpan(
                text:
                    '${isVerse(i - 1) ? ' * ' : '﴿'}${p.text}'
                    '${isVerse(i + 1) ? '' : '﴾'}',
                style: quoted,
                recognizer: _taps[i],
              ),
        ],
      ),
    );
  }
}

/// Verses that tell the story, with their tafsir.
class _PassagePage extends StatelessWidget {
  const _PassagePage(this.passage, this.listening, this.onOpen);
  final Part passage;
  final Listening? listening;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('سورة ${surahName(passage.surah)}'),
      actions: [
        IconButton(
          onPressed: () {
            Navigator.popUntil(context, (route) => route.isFirst);
            onOpen(pageOf(passage.surah, passage.from));
          },
          icon: const Icon(Icons.menu_book_outlined),
          tooltip: 'افتح في المصحف',
        ),
      ],
    ),
    body: OnlineView(
      load: () => (listening?.source ?? QuranAudio()).tafsirOf(passage),
      builder: (context, tafsir) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        itemCount: tafsir.length,
        separatorBuilder: (_, _) => const Divider(height: 32),
        itemBuilder: (context, i) {
          final (verses: v, :text) = tafsir[i];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text(
                [
                  for (var n = v.from; n <= v.to; n++)
                    verseWithNumber(v.surah, n),
                ].map((verse) => '${verse.$1}${verse.$2}').join(' '),
                style: scripture.copyWith(fontSize: 21, height: 1.9),
              ),
              Text(text, style: const TextStyle(fontSize: 16, height: 1.8)),
            ],
          );
        },
      ),
    ),
  );
}
