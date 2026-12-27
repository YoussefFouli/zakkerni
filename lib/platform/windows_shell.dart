import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../adhkar.dart';
import '../zikray.dart';
import '../ui/app.dart';
import '../ui/floating.dart';
import '../ui/panel.dart';
import 'speaker.dart';
import 'startup.dart';
import 'windows_system.dart';

Future<void> runWindows() async {
  await windowManager.ensureInitialized();
  final (diary, adhkar) = await openZikray();
  final zikray = Zikray(
    diary,
    adhkar,
    speaker: VoiceSpeaker(),
    isBusy: computerIsBusy,
  );

  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      size: robotBox,
      backgroundColor: Colors.transparent,
      skipTaskbar: true,
      alwaysOnTop: true,
      titleBarStyle: TitleBarStyle.hidden,
      windowButtonVisibility: false,
    ),
    () async {
      await windowManager.setAsFrameless();
      await windowManager.setResizable(false);
      await windowManager.setAlignment(Alignment.bottomRight);
      await windowManager.show(inactive: true);
    },
  );
  runApp(ZikrayApp(home: WindowsShell(zikray: zikray)));
}

class WindowsShell extends StatefulWidget {
  const WindowsShell({super.key, required this.zikray});
  final Zikray zikray;

  @override
  State<WindowsShell> createState() => _WindowsShellState();
}

class _WindowsShellState extends State<WindowsShell> with TrayListener {
  late final Timer _timer;
  var _panel = false;
  Period? _adhkar;
  Size? _size;

  Zikray get zikray => widget.zikray;

  @override
  void initState() {
    super.initState();
    trayManager.addListener(this);
    unawaited(_tray());
    zikray.addListener(_fit);
    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(zikray.tick()),
    );
    unawaited(zikray.tick());
  }

  @override
  void dispose() {
    _timer.cancel();
    trayManager.removeListener(this);
    zikray.removeListener(_fit);
    super.dispose();
  }

  Future<void> _tray() async {
    await trayManager.setIcon('assets/tray.ico');
    await trayManager.setToolTip('Zakkerni');
    await trayManager.setContextMenu(
      Menu(
        items: [
          MenuItem(label: 'افتح Zakkerni', onClick: (_) => _open(true)),
          MenuItem.separator(),
          MenuItem(
            label: 'خروج',
            onClick: (_) => unawaited(windowManager.destroy()),
          ),
        ],
      ),
    );
  }

  @override
  void onTrayIconMouseDown() => _open(!_panel);

  @override
  void onTrayIconRightMouseDown() => unawaited(trayManager.popUpContextMenu());

  void _open(bool panel, {Period? adhkar}) {
    setState(() {
      _panel = panel;
      _adhkar = adhkar;
    });
    _fit();
    if (panel) unawaited(windowManager.focus());
  }

  /// The window is only as big as what it shows, so it never blocks the desktop.
  void _fit() {
    final size = _panel
        ? const Size(420, 700)
        : floatingSize(zikray, bubble: zikray.bubbleOpen);
    if (size == _size) return;
    _size = size;
    unawaited(() async {
      await windowManager.setSize(size);
      await windowManager.setAlignment(Alignment.bottomRight);
    }());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: zikray,
    builder: (context, _) => _panel
        ? ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Panel(
              zikray: zikray,
              startOnAdhkar: _adhkar,
              onClose: () => _open(false),
              platformSettings: [const _StartupSwitch()],
            ),
          )
        : Floating(
            zikray: zikray,
            bubble: zikray.bubbleOpen,
            onTap: () => _open(true),
            onOpenAdhkar: (period) {
              zikray.dismiss();
              _open(true, adhkar: period);
            },
          ),
  );
}

class _StartupSwitch extends StatefulWidget {
  const _StartupSwitch();

  @override
  State<_StartupSwitch> createState() => _StartupSwitchState();
}

class _StartupSwitchState extends State<_StartupSwitch> {
  var _on = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final on = await startsWithWindows();
    if (mounted) setState(() => _on = on);
  }

  @override
  Widget build(BuildContext context) => Card(
    child: SwitchListTile(
      title: const Text('يفتح مع Windows'),
      value: _on,
      onChanged: (v) async {
        await setStartsWithWindows(v);
        await _read();
      },
    ),
  );
}
