import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

import 'diary.dart';

/// The backup in the user's own account.
abstract class CloudBox {
  /// Both null while signed out.
  String? get id;
  String? get email;

  /// False when the user backs out.
  Future<bool> signIn();
  Future<void> signOut();

  /// Replaces what is stored with what [merge] makes of it, in one step.
  Future<void> exchange(String Function(String? stored) merge);

  /// Deletes the backup and the account.
  Future<void> erase();
}

/// The diary stays on the phone until the user signs in. Then each account has
/// its own, with its settings, on whatever phone it is used.
class Cloud extends ChangeNotifier {
  Cloud(this._diary, this._box, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Diary _diary;
  final CloudBox _box;
  final DateTime Function() _clock;

  bool working = false;
  bool failed = false;

  String? get email => _box.email;

  tz.TZDateTime? get savedAt {
    final ms = int.tryParse(_diary['set.cloudAt'] ?? '');
    return ms == null
        ? null
        : _diary.clock.now(DateTime.fromMillisecondsSinceEpoch(ms));
  }

  Future<void> signIn() => _run(() async {
    if (await _box.signIn()) await _save();
  });

  Future<void> backUp() async {
    if (email != null) await _run(_save);
  }

  Future<void> signOut() => _run(() async {
    await _box.signOut();
    _diary.put('set.cloudAt', '');
  });

  Future<void> erase() => _run(() async {
    await _box.erase();
    _diary
      ..put('set.cloudAt', '')
      ..leaveAccount();
  });

  // shortcut: one document holds it all, and Firestore stops at 1 MB, years of
  // daily use. Split it by year if a backup ever gets close.
  Future<void> _save() async {
    _diary.switchTo(_box.id!);
    await _box.exchange((stored) {
      if (stored != null) _diary.importShared(stored, settings: true);
      return _diary.exportShared(settings: true);
    });
    _diary.put('set.cloudAt', '${_clock().millisecondsSinceEpoch}');
  }

  Future<void> _run(Future<void> Function() job) async {
    if (working) return;
    working = true;
    failed = false;
    notifyListeners();
    try {
      await job();
    } on Exception catch (e) {
      debugPrint('Cloud: $e');
      failed = true;
    }
    working = false;
    notifyListeners();
  }
}
