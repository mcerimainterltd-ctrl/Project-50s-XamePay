// lib/core/services/xamepay_push.dart
// XAMEPAY_NOTICES_UI_V1: cancels this phone's push address at logout. Never blocks the logout.
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

Future<void> stopXamePayPush() async {
  try {
    if (Firebase.apps.isEmpty) return;
    await FirebaseMessaging.instance.deleteToken().timeout(const Duration(seconds: 5));
  } catch (_) {}
}
