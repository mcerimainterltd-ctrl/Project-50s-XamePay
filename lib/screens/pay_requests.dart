// lib/screens/pay_requests.dart
// XAMEPAY_REQUESTS_UI_V1: a money request with one-tap Pay. The server pays each request at most once.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../core/services/auth_service.dart';

const _card = Color(0xFF0A3327);
const _muted = Color(0xFF8FB5A5);
const _gold = Color(0xFFE6C978);

String _amount(dynamic currency, dynamic value) =>
    '${currency == 'NGN' ? '₦' : '$currency '}${NumberFormat('#,##0.00').format(value is num ? value : 0)}';

Future<List<Map<String, dynamic>>> loadPayRequests(String serverUrl, String userId) async {
  final r = await http.get(Uri.parse('$serverUrl/api/wallet/requests?userId=${Uri.encodeQueryComponent(userId)}'),
      headers: await AuthService().authenticatedHeaders()).timeout(const Duration(seconds: 15));
  final d = jsonDecode(r.body);
  if (d is! Map || d['success'] != true || d['requests'] is! List) return [];
  return (d['requests'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

// Opens the request over the wallet. Returns true when it was paid.
Future<bool?> showPayRequest(BuildContext context, String serverUrl, String userId, Map<String, dynamic> request) =>
    showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, backgroundColor: _card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
          child: PayRequestCard(serverUrl: serverUrl, userId: userId, request: request,
              onDone: (paid) { if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop(paid); }))),
    );

class PayRequestCard extends StatefulWidget {
  final String serverUrl, userId;
  final Map<String, dynamic> request;
  final void Function(bool paid) onDone;
  const PayRequestCard({super.key, required this.serverUrl, required this.userId, required this.request, required this.onDone});
  @override
  State<PayRequestCard> createState() => _PayRequestCardState();
}

class _PayRequestCardState extends State<PayRequestCard> {
  bool _busy = false;
  String? _error;

  Future<void> _send(bool pay) async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    String? problem;
    try {
      final r = await http.post(Uri.parse('${widget.serverUrl}/api/wallet/requests/${pay ? 'pay' : 'decline'}'),
          headers: await AuthService().authenticatedHeaders(),
          body: jsonEncode({'userId': widget.userId, 'id': widget.request['id']})).timeout(const Duration(seconds: 25));
      final d = jsonDecode(r.body);
      if (d is! Map || d['success'] != true) problem = '${(d is Map ? d['message'] : null) ?? 'That did not work. Please try again.'}';
    } catch (_) {
      problem = pay ? 'We could not confirm this payment. Tap Pay again. You will not be charged twice.' : 'Check your connection and try again.';
    }
    if (!mounted) return;
    if (problem != null) { setState(() { _busy = false; _error = problem; }); return; }
    if (pay) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
          content: Text('✅ ${_amount(widget.request['currency'], widget.request['amount'])} paid to ${widget.request['fromName']}')));
    }
    widget.onDone(pay);
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.request;
    final note = '${q['note'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Money request', style: TextStyle(color: _gold, fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text('${q['fromName']}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
        Text('XameID ${q['fromId']}', style: const TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 10),
        Text(_amount(q['currency'], q['amount']), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6),
            child: Text('“$note”', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 14))),
        const SizedBox(height: 8),
        Text('Fee ${_amount(q['currency'], q['fee'])} · You pay ${_amount(q['currency'], q['total'])}', style: const TextStyle(color: _muted, fontSize: 13)),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFB4A9), fontSize: 13))),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, side: const BorderSide(color: Colors.white24), minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : () => _send(false), child: const Text('Decline'))),
          const SizedBox(width: 12),
          Expanded(flex: 2, child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : () => _send(true),
              child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Text('Pay', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)))),
        ]),
      ]),
    );
  }
}
