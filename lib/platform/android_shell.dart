import 'dart:async';
import 'dart:ui';

import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:zikray_android/zikray_android.dart';

import '../adhkar.dart';
import '../cloud.dart';
import '../companion.dart';
import '../listening.dart';
import '../prayers.dart';
import '../reciters.dart';
import '../zikray.dart';
import '../ui/adhan_card.dart';
import '../ui/app.dart';
import '../ui/cloud_card.dart';
import '../ui/floating.dart';
import '../ui/panel.dart';
import '../ui/welcome.dart';
import 'firebase.dart';
import 'speaker.dart';
import 'startup.dart';

const _alarmId = 1;
const _noticeId = 1;
const _newsId = 2;
const _prayedAction = 'prayed';
const _hushAction = 'hush';
final _notices = FlutterLocalNotificationsPlugin();

/// On the phone the alarm speaks; the screens only hush it.
class _NoticeSpeaker implements Speaker {
  @override
  Future<void> say(String? text) async {}
  @override
  Future<void> stop() async {
    await hushVoice();
    await _notices.cancel(id: _noticeId);
  }
}

Future<void> _initNotices() => _notices.initialize(
  settings: const InitializationSettings(
    android: AndroidInitializationSettings('ic_stat_zikray'),
  ),
  onDidReceiveBackgroundNotificationResponse: onNoticeAction,
);

Future<void> _schedule(Companion companion) {
  final at = companion.nextAlert(companion.clock.now(DateTime.now()));
  return AndroidAlarmManager.oneShotAt(
    at,
    _alarmId,
    onAlarm,
    // Older phones hold back the other alarms for minutes while they sleep.
    alarmClock: companion.momentAt(at).isAdhan,
    exact: true,
    wakeup: true,
    allowWhileIdle: true,
    rescheduleOnReboot: true,
  );
}

/// One alarm at a time: look at the diary, speak if it is still needed, set the next.
@pragma('vm:entry-point')
Future<void> onAlarm() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final (diary, adhkar) = await openZikray();
  final companion = Companion(diary, adhkar);
  // First of all, so that nothing below can break the chain of alarms.
  await _schedule(companion);
  await _initNotices();
  final m = companion.momentAt(companion.clock.now(DateTime.now()));
  if (!companion.announce(m)) return;
  if (m.isAdhan) await hushRecitation();
  final isBusy = await phoneIsBusy();
  if (m.isAdhan &&
      diary.playsAdhan(isBusy: isBusy, inCall: await phoneIsInCall()) &&
      await sayAdhan(
        m.slot!.prayer.name,
        title: 'أذان ${m.slot!.prayer.label}',
      )) {
    return _notify(m, adhan: true);
  }
  final speaks = diary.sound && !isBusy;
  if (m.recording case final recording? when speaks) {
    if (await sayZikr(recording, title: m.title, text: m.text)) return;
  }
  await _notify(m);
  if (speaks) await VoiceSpeaker(chime: false).say(m.speech);
}

Future<void> _tryAdhan(Prayer prayer) async {
  await showAlarmVolume();
  await sayAdhan(prayer.name, title: 'أذان ${prayer.label}');
}

/// During the [adhan] it makes no sound of its own.
Future<void> _notify(Moment m, {bool adhan = false}) {
  final loud = m.mood != Mood.dhikr;
  final style = BigTextStyleInformation(m.text);
  final actions = [
    if (m.slot != null) const AndroidNotificationAction(_prayedAction, 'صليت'),
    if (adhan)
      const AndroidNotificationAction(
        _hushAction,
        'وقّف الأذان',
        cancelNotification: false,
      ),
  ];
  return _notices.show(
    id: _noticeId,
    title: m.title,
    body: m.text,
    payload: m.slot == null ? null : '${m.slot!.day}|${m.slot!.prayer.name}',
    notificationDetails: NotificationDetails(
      // A channel keeps its first sound for good, hence one without.
      android: AndroidNotificationDetails(
        adhan
            ? 'calls'
            : loud
            ? 'prayers'
            : 'adhkar',
        adhan
            ? 'الصلاة مع الأذان'
            : loud
            ? 'الصلاة'
            : 'الأذكار',
        playSound: !adhan,
        importance: loud ? Importance.max : Importance.defaultImportance,
        priority: loud ? Priority.high : Priority.defaultPriority,
        category: loud ? AndroidNotificationCategory.alarm : null,
        styleInformation: style,
        actions: actions,
      ),
    ),
  );
}

@pragma('vm:entry-point')
Future<void> onNoticeAction(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  if (response.actionId == _hushAction) return hushVoice();
  if (response.actionId != _prayedAction) return;
  final (diary, _) = await openZikray();
  final now = DateTime.now();
  final slot = slotFromPayload(diary.clock, response.payload, now);
  if (slot == null) return;
  diary.setPrayed(slot, now);
  await _NoticeSpeaker().stop();
}

Slot? slotFromPayload(PrayerClock clock, String? payload, DateTime instant) {
  final now = clock.now(instant);
  return [
    ...clock.daysBack(now, 1),
    ...clock.day(now),
  ].where((s) => '${s.day}|${s.prayer.name}' == payload).firstOrNull;
}

const _news = AndroidNotificationChannel('news', 'أخبار Zakkerni');

/// Messages sent from the Firebase console. Android shows them by itself while
/// the app is away.
Future<void> _listenForNews() async {
  await _notices
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(_news);
  FirebaseMessaging.onMessage.listen((message) {
    final notice = message.notification;
    if (notice == null) return;
    _notices.show(
      id: _newsId,
      title: notice.title,
      body: notice.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(_news.id, _news.name),
      ),
    );
  });
}

Future<void> _showRobot(double pixelRatio) async {
  if (!await FlutterOverlayWindow.isPermissionGranted() ||
      await FlutterOverlayWindow.isActive()) {
    return;
  }
  await FlutterOverlayWindow.showOverlay(
    width: (robotBox.width * pixelRatio).round(),
    height: (robotBox.height * pixelRatio).round(),
    alignment: OverlayAlignment.bottomRight,
    enableDrag: true,
    overlayTitle: 'Zakkerni معاك',
    overlayContent: 'الروبوت ظاهر على الشاشة',
    notificationIcon: 'ic_stat_zikray',
  );
}

Future<void> runAndroid() async {
  final (diary, adhkar) = await openZikray();
  await _initNotices();
  final zikray = Zikray(
    diary,
    adhkar,
    speaker: _NoticeSpeaker(),
    isBusy: phoneIsBusy,
    announces: false,
  );
  final cloud = await startFirebase(diary);
  if (cloud != null) await _listenForNews();
  runApp(
    ZikrayApp(
      home: AndroidShell(
        zikray: zikray,
        cloud: cloud,
        listening: Listening(diary, QuranAudio(), AudioPlayer()),
      ),
    ),
  );
}

class AndroidShell extends StatefulWidget {
  const AndroidShell({
    super.key,
    required this.zikray,
    required this.listening,
    this.cloud,
  });
  final Zikray zikray;
  final Listening listening;
  final Cloud? cloud;

  @override
  State<AndroidShell> createState() => _AndroidShellState();
}

class _AndroidShellState extends State<AndroidShell> {
  late final Timer _timer;
  late final AppLifecycleListener _life;
  var _robotAllowed = false;
  var _visit = 0;
  Period? _adhkar;

  Zikray get zikray => widget.zikray;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onResume: () => unawaited(_arrive()),
      onPause: () => unawaited(_leave()),
    );
    _timer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => unawaited(zikray.tick()),
    );
    if (_welcomed) unawaited(_start());
  }

  bool get _welcomed => zikray.diary['set.welcomed'] == '1';

  Future<void> _welcome(bool robot) async {
    zikray.diary
      ..put('set.robot', robot ? '1' : '0')
      ..put('set.welcomed', '1');
    await _start();
    if (robot && !_robotAllowed) await FlutterOverlayWindow.requestPermission();
  }

  Future<void> _start() async {
    await _notices
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    // Starts a second engine, so it waits until the first screen is up.
    await AndroidAlarmManager.initialize();
    await _schedule(zikray.companion);
    _followChanges();
    await _arrive();
  }

  /// Another city or setting moves the next alarm, also while the app stays open.
  void _followChanges() {
    Timer? soon;
    zikray.diary.addListener(() {
      soon?.cancel();
      soon = Timer(
        const Duration(seconds: 1),
        () => unawaited(_schedule(zikray.companion)),
      );
    });
  }

  Future<void> _arrive() async {
    if (!_welcomed) return;
    await zikray.tick();
    unawaited(widget.cloud?.backUp());
    final allowed = await FlutterOverlayWindow.isPermissionGranted();
    if (!mounted) return;
    setState(() {
      _robotAllowed = allowed;
      final open = Period.values.asNameMap()[zikray.diary['set.open']];
      if (open != null) {
        zikray.diary.put('set.open', '');
        _adhkar = open;
        _visit++;
      }
    });
    if (zikray.diary['set.robot'] != '0') {
      await _showRobot(MediaQuery.devicePixelRatioOf(context));
      // In here it would only cover the tabs.
      await FlutterOverlayWindow.setOverlayVisible(visible: false);
    }
  }

  Future<void> _leave() async {
    if (!_welcomed) return;
    await _schedule(zikray.companion);
    unawaited(widget.cloud?.backUp());
    await FlutterOverlayWindow.setOverlayVisible(visible: true);
  }

  @override
  void dispose() {
    _timer.cancel();
    _life.dispose();
    super.dispose();
  }

  Future<void> _setRobot(bool on) async {
    zikray.diary.put('set.robot', on ? '1' : '0');
    if (!on) {
      await FlutterOverlayWindow.closeOverlay();
    } else if (!_robotAllowed) {
      await FlutterOverlayWindow.requestPermission();
    } else {
      await _showRobot(MediaQuery.devicePixelRatioOf(context));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: zikray,
    builder: (context, _) => _welcomed ? _panel(context) : _welcomePage(),
  );

  Widget _welcomePage() => Welcome(
    cloud: widget.cloud,
    onDone: (robot) => unawaited(_welcome(robot)),
  );

  Future<void> _findMosques() async {
    if (await openMap('مسجد') || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('مفيش تطبيق خرايط على الموبايل ده.')),
    );
  }

  Widget _panel(BuildContext context) => Panel(
    key: ValueKey(_visit),
    zikray: zikray,
    listening: widget.listening,
    onMosques: () => unawaited(_findMosques()),
    startOnAdhkar: _adhkar,
    compass: (city) =>
        compass(latitude: city.latitude, longitude: city.longitude),
    platformSettings: [
      if (widget.cloud case final cloud?) CloudCard(cloud: cloud),
      AdhanCard(
        diary: zikray.diary,
        onTry: (prayer) => unawaited(_tryAdhan(prayer)),
        onStop: () => unawaited(hushVoice()),
        onAppSettings: () => unawaited(openAppSettings()),
      ),
      Card(
        child: SwitchListTile(
          title: const Text('الروبوت فوق التطبيقات'),
          subtitle: _robotAllowed
              ? null
              : const Text('محتاج إذن الظهور فوق التطبيقات'),
          value: _robotAllowed && zikray.diary['set.robot'] != '0',
          onChanged: (v) => unawaited(_setRobot(v)),
        ),
      ),
      if (widget.cloud != null)
        Card(
          child: SwitchListTile(
            title: const Text('الإحصائيات وتقارير الأعطال'),
            value: zikray.diary.stats,
            onChanged: (v) {
              zikray.diary.put('set.stats', v ? '1' : '0');
              unawaited(shareStats(v));
            },
          ),
        ),
    ],
  );
}

/// The floating robot, in its own isolate.
Future<void> runAndroidOverlay() async {
  final (diary, adhkar) = await openZikray();
  await _initNotices();
  final zikray = Zikray(
    diary,
    adhkar,
    speaker: _NoticeSpeaker(),
    isBusy: phoneIsBusy,
    announces: false,
  );
  runApp(ZikrayApp(home: _OverlayShell(zikray: zikray)));
}

class _OverlayShell extends StatefulWidget {
  const _OverlayShell({required this.zikray});
  final Zikray zikray;

  @override
  State<_OverlayShell> createState() => _OverlayShellState();
}

class _OverlayShellState extends State<_OverlayShell> {
  late final Timer _timer;
  var _peek = false;
  Size _size = robotBox;

  Zikray get zikray => widget.zikray;
  bool get _bubble => _peek || zikray.bubbleOpen;

  @override
  void initState() {
    super.initState();
    zikray.addListener(_fit);
    _timer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => unawaited(zikray.tick()),
    );
    unawaited(zikray.tick());
  }

  @override
  void dispose() {
    _timer.cancel();
    zikray.removeListener(_fit);
    super.dispose();
  }

  /// This code already runs before the robot is on screen, so the size is only
  /// taken as set once there is a window to resize.
  Future<void> _fit() async {
    final size = floatingSize(zikray, bubble: _bubble);
    if (size == _size || !await FlutterOverlayWindow.isActive()) return;
    _size = size;
    await FlutterOverlayWindow.resizeOverlay(
      size.width.round(),
      size.height.round(),
      true,
    );
  }

  void _tap() {
    setState(() => _peek = !_bubble);
    if (_peek) {
      unawaited(_fit());
    } else {
      zikray.dismiss();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: zikray,
    builder: (context, _) => Floating(
      zikray: zikray,
      bubble: _bubble,
      onTap: _tap,
      onHide: _tap,
      onOpenAdhkar: (period) {
        zikray.diary.put('set.open', period.name);
        setState(() => _peek = false);
        zikray.dismiss();
        unawaited(openApp());
      },
    ),
  );
}
