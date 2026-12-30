// lib/core/services/update_service.dart
// XAMEPAY_UPDATE_PROMPT_V1: offers a newer approved build. The user chooses Update or Not now, and is never blocked.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class AppUpdate {
  final String version, url;
  final int build;
  const AppUpdate(this.version, this.build, this.url);
}

class UpdateService {
  static const _buildKey = 'xamepay_update_asked_build_v1';
  static const _untilKey = 'xamepay_update_ask_after_v1';
  static DateTime? _lastCheck;
  static bool _showing = false;

  /// The newer build, or null when this phone is up to date or the server could not be reached.
  static Future<AppUpdate?> find(String serverUrl) async {
    try {
      final info = await PackageInfo.fromPlatform();
      final mine = int.tryParse(info.buildNumber) ?? 0;
      if (mine <= 0) return null;
      final r = await http.get(Uri.parse('$serverUrl/api/xamepay/version')
          .replace(queryParameters: {'platform': Platform.isIOS ? 'ios' : 'android'}))
          .timeout(const Duration(seconds: 10));
      final d = jsonDecode(r.body);
      if (r.statusCode != 200 || d is! Map || d['available'] != true) return null;
      final build = (d['buildNumber'] as num?)?.toInt() ?? 0;
      final url = '${d['url'] ?? ''}';
      if (build <= mine || !url.startsWith('https://')) return null;
      return AppUpdate('${d['version'] ?? ''}', build, url);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> open(AppUpdate u) async {
    try {
      return await launchUrl(Uri.parse(u.url), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Future<void> _askAgainAfter(int build, Duration wait) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_buildKey, build);
    await p.setInt(_untilKey, DateTime.now().add(wait).millisecondsSinceEpoch);
  }

  /// Shows the choice when there is a newer build. It appears only over the wallet page, never over a payment.
  static Future<void> offer(BuildContext context, String serverUrl) async {
    final last = _lastCheck;
    if (_showing || (last != null && DateTime.now().difference(last) < const Duration(minutes: 30))) return;
    _lastCheck = DateTime.now();
    final u = await find(serverUrl);
    if (u == null) return;
    final p = await SharedPreferences.getInstance();
    if (p.getInt(_buildKey) == u.build &&
        DateTime.now().millisecondsSinceEpoch < (p.getInt(_untilKey) ?? 0)) return;
    if (!context.mounted || _showing) return;
    if (ModalRoute.of(context)?.isCurrent != true) { _lastCheck = null; return; }
    _showing = true;
    try {
      final yes = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF0A3327),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          icon: const Icon(Icons.system_update, color: Color(0xFFE6C978), size: 34),
          title: const Text('Update available', textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          content: Text('XamePay ${u.version} (build ${u.build}) is ready, with the latest improvements and fixes. '
              'Your wallet and savings stay as they are.', textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4)),
          actionsAlignment: MainAxisAlignment.center,
          actionsOverflowAlignment: OverflowBarAlignment.center,
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Not now', style: TextStyle(color: Colors.white70))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0FA66F),
                  foregroundColor: Colors.white, minimumSize: const Size(120, 44)),
              onPressed: () => Navigator.pop(ctx, true), child: const Text('Update')),
          ],
        ),
      );
      if (yes == true) {
        final opened = await open(u);
        await _askAgainAfter(u.build, opened ? const Duration(hours: 1) : Duration.zero);
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Could not open the download. Please try again.'), behavior: SnackBarBehavior.floating));
        }
      } else {
        // null means it was closed by the back button or the app lock, not by a choice
        await _askAgainAfter(u.build, Duration(hours: yes == false ? 24 : 1));
      }
    } finally {
      _showing = false;
    }
  }
}

/// A line in Settings, so someone who chose "Not now" can still update whenever they like.
class UpdateLine extends StatefulWidget {
  final String serverUrl;
  const UpdateLine({super.key, required this.serverUrl});
  @override State<UpdateLine> createState() => _UpdateLineState();
}

class _UpdateLineState extends State<UpdateLine> {
  AppUpdate? _u;

  @override void initState() {
    super.initState();
    UpdateService.find(widget.serverUrl).then((u) { if (mounted) setState(() => _u = u); });
  }

  @override
  Widget build(BuildContext context) {
    final u = _u;
    if (u == null) return const SizedBox.shrink();
    return Center(child: TextButton.icon(
      onPressed: () => UpdateService.open(u),
      icon: const Icon(Icons.system_update, size: 18, color: Color(0xFFE6C978)),
      label: Text('Update to build ${u.build}', style: const TextStyle(color: Color(0xFFE6C978), fontSize: 13)),
    ));
  }
}
