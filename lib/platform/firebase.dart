import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../cloud.dart';
import '../diary.dart';

/// Null when Firebase cannot start: the robot works without it.
Future<Cloud?> startFirebase(Diary diary) async {
  try {
    await Firebase.initializeApp();
    final crashes = FirebaseCrashlytics.instance;
    FlutterError.onError = crashes.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      crashes.recordError(error, stack, fatal: true);
      return true;
    };
    await shareStats(diary.stats);
    return Cloud(diary, _FirebaseBox());
  } on Exception catch (e) {
    debugPrint('Firebase: $e');
    return null;
  }
}

/// Crashes and plain usage numbers, never what the user prayed or read.
Future<void> shareStats(bool on) async {
  final send = on && !kDebugMode;
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(send);
  await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(send);
}

class _FirebaseBox implements CloudBox {
  final _auth = FirebaseAuth.instance;
  late final _google = GoogleSignIn.instance.initialize();

  DocumentReference<Map<String, dynamic>> get _backup =>
      FirebaseFirestore.instance.doc('backups/${_auth.currentUser!.uid}');

  @override
  String? get id => _auth.currentUser?.uid;

  @override
  String? get email => _auth.currentUser?.email;

  Future<AuthCredential> _credential() async {
    await _google;
    final account = await GoogleSignIn.instance.authenticate();
    return GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
  }

  @override
  Future<bool> signIn() async {
    try {
      await _auth.signInWithCredential(await _credential());
      return true;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await _google;
    await GoogleSignIn.instance.signOut();
    await _auth.signOut();
  }

  @override
  Future<void> exchange(String Function(String? stored) merge) =>
      FirebaseFirestore.instance.runTransaction((t) async {
        final stored = (await t.get(_backup)).data()?['diary'] as String?;
        t.set(_backup, {
          'diary': merge(stored),
          'at': FieldValue.serverTimestamp(),
        });
      });

  @override
  Future<void> erase() async {
    // Firebase deletes an account only soon after its owner signed in.
    await _auth.currentUser!.reauthenticateWithCredential(await _credential());
    await _backup.delete();
    await _auth.currentUser!.delete();
    await GoogleSignIn.instance.signOut();
  }
}
