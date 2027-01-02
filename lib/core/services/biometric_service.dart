// lib/core/services/biometric_service.dart
// XAMEPAY_BIOMETRIC_V1: opens XamePay with a fingerprint or face instead of the 6-digit code.
// The phone does the check and XamePay only hears yes or no. Nothing about the finger or face is seen, stored or sent.
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/error_codes.dart' as codes;
import 'package:local_auth/local_auth.dart';

enum BioResult { ok, cancelled, blocked, unavailable }

class BiometricService {
  static const _s = FlutterSecureStorage();
  static const _kOn = 'xamepay:bio_on'; // holds the salt of the code it was switched on with
  static const _kAsked = 'xamepay:bio_asked';
  static const _kCodeAt = 'xamepay:bio_code_at';
  static const _kSalt = 'xamepay:lock_salt';
  static const _device = MethodChannel('xamepay/device');
  static final _auth = LocalAuthentication();

  /// The code itself is asked for at least this often, so nobody forgets it.
  static const codeEvery = Duration(days: 14);

  static bool get faceFirst => Platform.isIOS;

  /// True when this phone can do it and the owner has a finger or face saved on it.
  static Future<bool> available() async {
    try {
      // The Android library needs Android 9 or later here. Older phones keep using the code.
      if (Platform.isAndroid && (await _device.invokeMethod<int>('sdk') ?? 0) < 28) return false;
      if (!await _auth.isDeviceSupported() || !await _auth.canCheckBiometrics) return false;
      final kinds = await _auth.getAvailableBiometrics();
      // On Android, a simple face unlock that a photo may fool does not count.
      return Platform.isAndroid ? kinds.contains(BiometricType.strong) : kinds.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Why the switch cannot be used here, in words for the owner. Empty when it can, or when the phone has no reader at all.
  static Future<String> whyNot() async {
    try {
      if (!await _auth.canCheckBiometrics) return '';
      if (Platform.isAndroid) {
        final sdk = await _device.invokeMethod<int>('sdk');
        if (sdk == null) return '';
        if (sdk < 28) return 'Needs Android 9 or later. Use your 6-digit code.';
      }
      if (await available()) return '';
      final kinds = await _auth.getAvailableBiometrics();
      if (kinds.isEmpty) return 'Add a fingerprint or face in your phone settings to use this.';
      return 'The fingerprint or face on this phone cannot be used here. Use your 6-digit code.';
    } catch (_) {
      return '';
    }
  }

  /// Android only: false once a fingerprint or face was added to this phone after the switch was turned on.
  static Future<bool> unchanged() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _device.invokeMethod<bool>('sealValid') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// A new code, or another account, has another salt, so an old switch never carries over.
  static Future<bool> isOn() async {
    try {
      final on = await _s.read(key: _kOn);
      return on != null && on.isNotEmpty && on == await _s.read(key: _kSalt);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> codeIsRecent() async {
    try {
      final at = DateTime.tryParse(await _s.read(key: _kCodeAt) ?? '');
      if (at == null) return false;
      final age = DateTime.now().difference(at);
      return !age.isNegative && age < codeEvery;
    } catch (_) {
      return false;
    }
  }

  static Future<void> codeEntered() async {
    try {
      await _s.write(key: _kCodeAt, value: DateTime.now().toIso8601String());
    } catch (_) {}
  }

  static Future<bool> shouldOffer() async {
    try {
      if (await isOn()) return false;
      if (await _s.read(key: _kAsked) == await _s.read(key: _kSalt)) return false;
      return await available();
    } catch (_) {
      return false;
    }
  }

  static Future<void> offered() async {
    try {
      await _s.write(key: _kAsked, value: await _s.read(key: _kSalt));
    } catch (_) {}
  }

  /// Switched on only after the phone has recognised the owner once.
  static Future<BioResult> turnOn() async {
    final r = await ask('Confirm it is you, to open XamePay this way');
    if (r != BioResult.ok) return r;
    try {
      final salt = await _s.read(key: _kSalt);
      if (salt == null || salt.isEmpty) return BioResult.unavailable;
      if (Platform.isAndroid && !(await _device.invokeMethod<bool>('sealMake') ?? false)) return BioResult.unavailable;
      await _s.write(key: _kOn, value: salt);
      return BioResult.ok;
    } catch (_) {
      return BioResult.unavailable;
    }
  }

  static Future<void> turnOff() async {
    try {
      await _s.delete(key: _kOn);
    } catch (_) {}
  }

  /// Fingerprints or faces on the phone changed: off again, and offered again after the code.
  static Future<void> phoneChanged() async {
    await turnOff();
    try {
      await _s.delete(key: _kAsked);
    } catch (_) {}
  }

  static Future<void> clear() async {
    for (final k in [_kOn, _kAsked, _kCodeAt]) {
      try {
        await _s.delete(key: k);
      } catch (_) {}
    }
  }

  static Future<BioResult> ask(String reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: false),
      );
      return ok ? BioResult.ok : BioResult.cancelled;
    } on PlatformException catch (e) {
      if (e.code == codes.lockedOut || e.code == codes.permanentlyLockedOut) return BioResult.blocked;
      return BioResult.unavailable;
    } catch (_) {
      return BioResult.unavailable;
    }
  }

  static String message(BioResult r) => switch (r) {
        BioResult.ok => '',
        BioResult.cancelled => '',
        BioResult.blocked => 'Too many tries. Enter your code.',
        BioResult.unavailable => 'Not available now. Enter your code.',
      };
}
