import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_10y.dart' as zones;

import '../adhkar.dart';
import '../diary.dart';

/// Shared by every entry point: app, floating robot, alarm.
Future<(Diary, Adhkar)> openZikray() async {
  zones.initializeTimeZones();
  final folder = await getApplicationSupportDirectory();
  return (
    Diary(File('${folder.path}/diary.json')),
    await loadAdhkar(rootBundle),
  );
}
