import 'dart:io';

import 'package:flutter/widgets.dart';

import 'platform/android_shell.dart';
import 'platform/windows_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await (Platform.isWindows ? runWindows() : runAndroid());
}

@pragma('vm:entry-point')
Future<void> overlayMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  await runAndroidOverlay();
}
