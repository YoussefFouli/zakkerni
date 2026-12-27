// Pictures of the real screens, to look at without a device:
//   flutter test tool/render_screens.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/prayers.dart';
import 'package:zikray/zikray.dart';
import 'package:zikray/ui/app.dart';
import 'package:zikray/ui/floating.dart';
import 'package:zikray/ui/more_page.dart';
import 'package:zikray/ui/panel.dart';

import '../test/helpers.dart';

Future<void> _font(String family, String path) =>
    (FontLoader(family)..addFont(
          Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
        ))
        .load();

void main() {
  setUpAll(() async {
    setUpZones();
    for (final f in ['Roboto', 'Segoe UI']) {
      await _font(f, 'C:/Windows/Fonts/segoeui.ttf');
    }
    await _font('Cairo', 'assets/fonts/Cairo.ttf');
    await _font(
      'MaterialIcons',
      'C:/develop/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });

  final day = PrayerClock(cities.first);
  Slot s(Prayer p) => slotOf(p);
  // The tab to show, or the page under "more", or neither for the bubble.
  final shots = <String, (DateTime Function(), Object?, Brightness)>{
    'fajr_bubble': (() => s(Prayer.fajr).at, null, Brightness.light),
    'day_today': (() => s(Prayer.dhuhr).at, 0, Brightness.light),
    'asr_adhkar': (() => s(Prayer.asr).at, 2, Brightness.light),
    'maghrib_zikr': (
      () => s(Prayer.maghrib).at.add(const Duration(minutes: 20)),
      null,
      Brightness.light,
    ),
    'dhuhr_tapped': (
      () => s(Prayer.dhuhr).at.add(const Duration(minutes: 110)),
      null,
      Brightness.light,
    ),
    'asr_unprayed_zikr': (
      () => s(Prayer.asr).at.add(const Duration(minutes: 25)),
      null,
      Brightness.dark,
    ),
    'day_dark': (() => s(Prayer.dhuhr).at, 0, Brightness.dark),
    'maghrib_today': (() => s(Prayer.maghrib).at, 0, Brightness.light),
    'quran': (() => s(Prayer.dhuhr).at, 1, Brightness.light),
    'quran_dark': (() => s(Prayer.dhuhr).at, 1, Brightness.dark),
    'more': (() => s(Prayer.dhuhr).at, 3, Brightness.light),
    for (final m in More.values) ...{
      'more_${m.name}': (() => s(Prayer.dhuhr).at, m, Brightness.light),
      'more_${m.name}_dark': (() => s(Prayer.dhuhr).at, m, Brightness.dark),
    },
  };
  shots.forEach((name, shot) {
    testWidgets(name, (t) async {
      final (at, tab, brightness) = shot;
      final diary = memoryDiary();
      for (var back = 1; back < 7; back++) {
        for (final x in day.daysBack(cairo(12, 0), back)) {
          if ((back + x.prayer.index) % 5 != 0) diary.setPrayed(x, x.at);
        }
      }
      if (name == 'maghrib_zikr') {
        diary.setPrayed(s(Prayer.maghrib), s(Prayer.maghrib).at);
      }
      final zikray = Zikray(
        diary,
        realAdhkar(),
        speaker: quietSpeaker(),
        clock: at,
      );
      await zikray.tick();
      final size = tab == null
          ? floatingSize(zikray, bubble: true)
          : const Size(420, 700);
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      t.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: ZikrayApp(
            home: tab == null
                ? Floating(
                    zikray: zikray,
                    bubble: true,
                    onTap: () {},
                    onOpenAdhkar: (_) {},
                  )
                : Panel(
                    zikray: zikray,
                    onClose: () {},
                    compass: (_) => Stream.value(100),
                  ),
          ),
        ),
      );
      if (tab != null) {
        await t.tap(
          find.byType(NavigationDestination).at(tab is int ? tab : 3),
        );
        await t.pump();
      }
      if (tab is More) await t.tap(find.text(tab.label));
      await t.pump(const Duration(seconds: 1));
      await t.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/screens/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
      await t.pumpWidget(const SizedBox());
      zikray.dispose();
    });
  });
}
