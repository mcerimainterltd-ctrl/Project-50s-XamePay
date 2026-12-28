// lib/screens/notices_bell.dart
// XAMEPAY_NOTICES_UI_V1: the bell, the notifications page, and push registration for XamePay.
// Push problems are ignored on purpose: the wallet must always open, and every message is also in the list.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../core/services/auth_service.dart';
import '../core/services/push_service.dart';
import '../core/services/socket_service.dart';
import 'pay_requests.dart';
import 'support_config.dart'; // XAMEPAGE_SUPPORT_UI_V1

const _bg = Color(0xFF04231B);
const _card = Color(0xFF0A3327);
const _muted = Color(0xFF8FB5A5);
const _gold = Color(0xFFE6C978);

Future<Map<String, dynamic>> _call(String url, [Map<String, dynamic>? body]) async {
  final headers = await AuthService().authenticatedHeaders();
  final uri = Uri.parse(url);
  final r = await (body == null ? http.get(uri, headers: headers) : http.post(uri, headers: headers, body: jsonEncode(body)))
      .timeout(const Duration(seconds: 15));
  return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
}

class NoticesBell extends StatefulWidget {
  final String serverUrl, userId;
  final VoidCallback? onPaid; // XAMEPAY_REQUESTS_UI_V1
  const NoticesBell({super.key, required this.serverUrl, required this.userId, this.onPaid});
  @override
  State<NoticesBell> createState() => _NoticesBellState();
}

class _NoticesBellState extends State<NoticesBell> with WidgetsBindingObserver {
  int _unread = 0;
  final Set<String> _asked = {};
  bool _asking = false, _askAgain = false;
  StreamSubscription<RemoteMessage>? _messages;
  StreamSubscription<String>? _tokens;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    payRequestPing.addListener(_count);
    _count();
    _startPush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    payRequestPing.removeListener(_count);
    _messages?.cancel();
    _tokens?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _count();
  }

  // XAMEPAY_REQUESTS_UI_V1: shows each waiting money request once, and only while the wallet itself is on screen.
  Future<void> _requests() async {
    if (_asking) { _askAgain = true; return; }
    _asking = true;
    try {
      do {
        _askAgain = false;
        for (final r in await loadPayRequests(widget.serverUrl, widget.userId)) {
          if (_asked.contains('${r['id']}')) continue;
          if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
          _asked.add('${r['id']}');
          final paid = await showPayRequest(context, widget.serverUrl, widget.userId, r);
          if (paid == true) widget.onPaid?.call();
        }
      } while (_askAgain && mounted);
    } catch (_) {
    } finally {
      _asking = false;
    }
  }

  Future<void> _count() async {
    if (widget.userId.isEmpty) return;
    unawaited(_requests());
    try {
      final d = await _call('${widget.serverUrl}/api/wallet/notices?userId=${Uri.encodeQueryComponent(widget.userId)}');
      if (mounted && d['success'] == true) setState(() => _unread = (d['unread'] as num?)?.toInt() ?? 0);
    } catch (_) {}
  }

  Future<void> _save(String token) async {
    try {
      await _call('${widget.serverUrl}/api/wallet/push-token', {'userId': widget.userId, 'token': token});
    } catch (_) {}
  }

  Future<void> _startPush() async {
    if (!Platform.isAndroid || widget.userId.isEmpty) return; // the iPhone app is not signed for push yet
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      await FlutterLocalNotificationsPlugin()
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel(
            'xamepay_wallet_alerts', 'XamePay Wallet Alerts',
            description: 'Wallet debit and credit notifications', importance: Importance.high,
          ));
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      if (!mounted) return;
      _tokens = messaging.onTokenRefresh.listen(_save);
      _messages = FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n != null) PushService().showAlertNotification(n.title ?? 'XamePay', n.body ?? '');
        _count();
      });
      final token = await messaging.getToken();
      if (token != null && mounted) await _save(token);
    } catch (e) {
      debugPrint('XamePay push not started: $e');
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => _NoticesPage(serverUrl: widget.serverUrl, userId: widget.userId, onPaid: widget.onPaid)));
    await _count();
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: _unread > 0 ? '$_unread new notifications' : 'Notifications',
        onPressed: _open,
        icon: Badge(
          isLabelVisible: _unread > 0,
          label: Text(_unread > 9 ? '9+' : '$_unread'),
          child: const Icon(Icons.notifications_none, color: _gold),
        ),
      );
}

class _NoticesPage extends StatefulWidget {
  final String serverUrl, userId;
  final VoidCallback? onPaid;
  const _NoticesPage({required this.serverUrl, required this.userId, this.onPaid});
  @override
  State<_NoticesPage> createState() => _NoticesPageState();
}

class _NoticesPageState extends State<_NoticesPage> {
  List<Map<String, dynamic>>? _items;
  List<Map<String, dynamic>> _waiting = const [];
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final w = await loadPayRequests(widget.serverUrl, widget.userId);
      if (mounted) setState(() => _waiting = w);
    } catch (_) {}
    try {
      final d = await _call('${widget.serverUrl}/api/wallet/notices?userId=${Uri.encodeQueryComponent(widget.userId)}');
      if (!mounted) return;
      if (d['success'] != true) {
        setState(() => _error = '${d['message'] ?? 'Could not load your notifications.'}');
        return;
      }
      setState(() {
        _error = null;
        _items = ((d['notices'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
      if (((d['unread'] as num?) ?? 0) > 0) {
        await _call('${widget.serverUrl}/api/wallet/notices/read', {'userId': widget.userId});
      }
    } catch (_) {
      if (mounted && _items == null) setState(() => _error = 'Could not load your notifications. Check your connection.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(backgroundColor: _card, foregroundColor: Colors.white, elevation: 0,
          title: const Text('Notifications', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: SafeArea(
        child: _error != null
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(padding: const EdgeInsets.all(16),
                    child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70))),
                TextButton(onPressed: _load, child: const Text('Try again', style: TextStyle(color: _gold))),
              ]))
            : items == null
                ? const Center(child: CircularProgressIndicator(color: _gold))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(padding: const EdgeInsets.all(16), children: [
                      for (final q in _waiting)
                        Container(
                          key: ValueKey('${q['id']}'),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14), border: Border.all(color: _gold)),
                          child: PayRequestCard(serverUrl: widget.serverUrl, userId: widget.userId, request: q, onDone: (paid) {
                            if (mounted) setState(() => _waiting = _waiting.where((x) => x['id'] != q['id']).toList());
                            if (paid) widget.onPaid?.call();
                          }),
                        ),
                      if (items.isEmpty)
                        const Padding(padding: EdgeInsets.only(top: 40),
                            child: Text('No notifications yet.', textAlign: TextAlign.center, style: TextStyle(color: _muted))),
                      for (final n in items)
                        GestureDetector( // XAMEPAGE_SUPPORT_UI_V1: a support notice opens Get help
                          onTap: '${n['title']}'.startsWith('Support replied') ? () => openSupport(context) : null,
                          child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14),
                              border: n['read'] == true ? null : Border.all(color: _gold)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${n['title']}', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text('${n['body']}', style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4)),
                            const SizedBox(height: 6),
                            Text(_when(n['at']), style: const TextStyle(color: _muted, fontSize: 12)),
                          ]),
                        )),
                    ]),
                  ),
      ),
    );
  }

  String _when(dynamic iso) {
    final d = DateTime.tryParse('${iso ?? ''}');
    return d == null ? '' : DateFormat('d MMM yyyy, HH:mm').format(d.toLocal());
  }
}
