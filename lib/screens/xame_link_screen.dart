// lib/screens/xame_link_screen.dart
// XAME_LINK_UI_V1: the user's own payment page, with a QR code. Anyone can pay it from a browser, without the app.
// The server decides who sees this section, the address, the limits and the fee.
import 'dart:convert';
import 'dart:io';
import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import '../core/services/auth_service.dart';
import 'search_picker.dart'; // XAME_LINK_CURRENCY_V1

const _bg = Color(0xFF04231B);
const _card = Color(0xFF0A3327);
const _muted = Color(0xFF8FB5A5);
const _gold = Color(0xFFE6C978);
const _green = Color(0xFF0FA66F);
const _red = Color(0xFFFF8A80);

typedef _Json = Map<String, dynamic>;
String _s(dynamic v) => '${v ?? ''}';
num _n(dynamic v) => v is num ? v : 0;
_Json _map(dynamic v) => v is Map ? _Json.from(v) : <String, dynamic>{};
List<_Json> _list(dynamic v) => v is List ? v.map(_map).toList() : <_Json>[];
String _plain(num v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
String _naira(num v) => '₦${NumberFormat(v == v.roundToDouble() ? '#,##0' : '#,##0.00', 'en_US').format(v)}';

Future<_Json> _load(String serverUrl, String userId) async {
  final r = await http.get(
    Uri.parse('$serverUrl/api/wallet/xame-link').replace(queryParameters: {'userId': userId}),
    headers: await AuthService().authenticatedHeaders(),
  ).timeout(const Duration(seconds: 15));
  return _map(jsonDecode(r.body));
}

// Button on the wallet card. Draws nothing unless the server says this user can see the section.
class XameLinkEntry extends StatefulWidget {
  final String serverUrl, userId, refreshKey;
  final ValueChanged<bool> onVisible;
  const XameLinkEntry({super.key, required this.serverUrl, required this.userId, required this.refreshKey, required this.onVisible});
  @override
  State<XameLinkEntry> createState() => _XameLinkEntryState();
}

class _XameLinkEntryState extends State<XameLinkEntry> {
  bool _visible = false;
  @override
  void initState() { super.initState(); _check(); }
  @override
  void didUpdateWidget(XameLinkEntry old) { super.didUpdateWidget(old); if (old.refreshKey != widget.refreshKey || old.userId != widget.userId) _check(); }
  Future<void> _check() async {
    if (widget.userId.isEmpty) return;
    try {
      final d = await _load(widget.serverUrl, widget.userId);
      if (mounted && d['success'] == true) { setState(() => _visible = d['visible'] == true); widget.onVisible(_visible); }
    } catch (_) {}
  }
  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Expanded(child: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => XameLinkScreen(serverUrl: widget.serverUrl, userId: widget.userId))),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0x80E6C978))),
          child: const Text('🔗 My Xame Link', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ),
    ));
  }
}

class _QrPainter extends CustomPainter {
  final String data;
  const _QrPainter(this.data);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black..isAntiAlias = false;
    final code = Barcode.qrCode(errorCorrectLevel: BarcodeQRCorrectionLevel.medium);
    for (final e in code.make(data, width: size.width, height: size.height)) {
      if (e is BarcodeBar && e.black) canvas.drawRect(Rect.fromLTWH(e.left, e.top, e.width, e.height), paint);
    }
  }
  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}

// Always black on white with a white border, so every phone camera can read it
Widget _qr(String data, double size) => Semantics(
      label: 'QR code of your Xame Link', image: true,
      child: Container(color: Colors.white, padding: const EdgeInsets.all(16), child: CustomPaint(size: Size.square(size), painter: _QrPainter(data))),
    );

class XameLinkScreen extends StatefulWidget {
  final String serverUrl, userId;
  const XameLinkScreen({super.key, required this.serverUrl, required this.userId});
  @override
  State<XameLinkScreen> createState() => _XameLinkScreenState();
}

class _XameLinkScreenState extends State<XameLinkScreen> {
  final _amount = TextEditingController(), _for = TextEditingController(), _shot = ScreenshotController();
  _Json? _data;
  String? _error;
  bool _busy = false;
  String _cur = ''; // XAME_LINK_CURRENCY_V1: '' is naira only

  @override
  void initState() { super.initState(); _get(); }
  @override
  void dispose() { _amount.dispose(); _for.dispose(); super.dispose(); }

  Future<void> _get() async {
    try {
      final d = await _load(widget.serverUrl, widget.userId);
      if (!mounted) return;
      setState(() {
        if (d['success'] == true && d['visible'] == true) { _data = d; _error = null; }
        else if (_data == null) { _error = 'Your Xame Link is not available right now.'; }
      });
    } catch (_) { if (mounted && _data == null) setState(() => _error = 'Could not open your Xame Link. Check your connection.'); }
  }

  double get _value => double.tryParse(_amount.text) ?? 0;
  // XAME_LINK_CURRENCY_V1: the server sends the currencies with today's rate (naira for one unit). Payments stay in naira.
  _Json? get _money { for (final c in _list(_data!['currencies'])) { if (_s(c['code']) == _cur && _n(c['naira']) > 0) return c; } return null; }
  num get _max => _money == null ? _n(_data!['maxAmount']) : _n(_data!['foreignMaxAmount']);
  bool get _amountOk => _amount.text.isEmpty || (_value >= _n(_data!['minAmount']) && _value <= _max);
  // Same rounding as the server: whole naira, paid on top
  int get _abroadFee => ((_value * _n(_data!['foreignFeePercent']) * 1e6).round() / 1e8).ceil();
  String _in(_Json c, num naira) => '${_s(c['sign'])}${NumberFormat(_n(c['digits']) == 0 ? '#,##0' : '#,##0.00', 'en_US').format(naira / _n(c['naira']))}';
  String get _about { final c = _money; return c == null || _value <= 0 || !_amountOk ? '' : 'about ${_in(c, _value + _abroadFee)} with the card fee'; }
  String get _link {
    final q = <String, String>{if (_amount.text.isNotEmpty && _amountOk) 'amount': _plain(_value), if (_about.isNotEmpty) 'cur': _cur, if (_for.text.trim().isNotEmpty) 'note': _for.text.trim()};
    final u = Uri.parse(_s(_data!['url']));
    return q.isEmpty ? u.toString() : u.replace(queryParameters: q).toString();
  }
  String get _message => 'Pay ${_s(_data!['name'])}${_amount.text.isNotEmpty && _amountOk ? ' ${_naira(_value)}' : ''}${_about.isEmpty ? '' : ' ($_about)'}${_for.text.trim().isEmpty ? '' : ' for ${_for.text.trim()}'}. No app needed:\n$_link';

  void _say(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  void _copy() { Clipboard.setData(ClipboardData(text: _link)); _say('Link copied.'); }

  Widget _poster() => Material(
        color: Colors.white,
        child: SizedBox(width: 360, child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('XamePay', style: TextStyle(color: _green, fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Text('Pay ${_s(_data!['name'])}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.black, fontSize: 20, fontWeight: FontWeight.w700)),
            if (_amount.text.isNotEmpty && _amountOk) Text(_naira(_value), style: const TextStyle(color: Colors.black, fontSize: 28, fontWeight: FontWeight.w800)),
            if (_about.isNotEmpty) Text(_about, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black87, fontSize: 14)),
            if (_for.text.trim().isNotEmpty) Text(_for.text.trim(), textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, fontSize: 14)),
            _qr(_link, 240),
            const Text('Scan with your phone camera to pay', style: TextStyle(color: Colors.black, fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(_about.isEmpty ? 'Card, bank transfer or USSD. No app needed.' : 'Pay by card from any country. No app needed.', style: const TextStyle(color: Colors.black54, fontSize: 12)),
          ]),
        )),
      );

  Future<void> _shareImage() async {
    setState(() => _busy = true);
    try {
      final bytes = await _shot.captureFromWidget(_poster(), context: context);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/my_xame_link.png');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)], text: _message);
    } catch (_) {
      if (mounted) _say('Could not make the picture. Please try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _box(List<Widget> c, {bool center = false}) => Container(
        width: double.infinity, margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: c));
  InputDecoration _dec(String label, {String? prefix, String? error}) => InputDecoration(filled: true, fillColor: _bg, labelText: label, counterText: '', errorText: error,
      errorStyle: const TextStyle(color: _red), labelStyle: const TextStyle(color: _muted), prefixText: prefix, prefixStyle: const TextStyle(color: Colors.white, fontSize: 16));

  Widget _equal(_Json c) => Container(
        width: double.infinity, margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x80E6C978))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_naira(_value)} is about ${_in(c, _value)}', style: const TextStyle(color: _gold, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('They pay about ${_in(c, _value + _abroadFee)} (${_naira(_value + _abroadFee)}) with the ${_n(_data!['foreignFeePercent'])}% card fee. You receive ${_naira(_value)}.',
              style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4)),
          const SizedBox(height: 4),
          Text("Today's rate: ${_s(c['sign'])}1 = ${_naira(_n(c['naira']))}. The card is charged in naira, and their bank sets the final rate.",
              style: const TextStyle(color: _muted, fontSize: 12, height: 1.4)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(backgroundColor: _card, foregroundColor: Colors.white, elevation: 0, title: const Text('My Xame Link', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: SafeArea(child: d == null
          ? Center(child: _error == null ? const CircularProgressIndicator(color: _green)
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(padding: const EdgeInsets.all(16), child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70))),
                  TextButton(onPressed: () { setState(() => _error = null); _get(); }, child: const Text('Try again', style: TextStyle(color: _gold))),
                ]))
          : RefreshIndicator(onRefresh: _get, child: ListView(padding: const EdgeInsets.all(16), children: [
              _box(center: true, [
                const Text('Anyone can scan this to pay you, without the app.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 14, height: 1.4)),
                const SizedBox(height: 14),
                ClipRRect(borderRadius: BorderRadius.circular(12), child: _qr(_link, 200)),
                const SizedBox(height: 12),
                GestureDetector(onTap: _copy, child: Text(_s(d['url']).replaceFirst('https://', ''), textAlign: TextAlign.center, style: const TextStyle(color: _gold, fontSize: 13))),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold), minimumSize: const Size(0, 46)),
                    onPressed: _amountOk ? _copy : null, icon: const Icon(Icons.copy, size: 18), label: const Text('Copy'))),
                  const SizedBox(width: 10),
                  Expanded(child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size(0, 46)),
                    onPressed: _amountOk ? () => Share.share(_message) : null, icon: const Icon(Icons.share, size: 18), label: const Text('Share'))),
                ]),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: _busy || !_amountOk ? null : _shareImage, icon: const Icon(Icons.qr_code_2, size: 20, color: _gold),
                  label: Text(_busy ? 'Please wait…' : 'Share the QR code as a picture', style: const TextStyle(color: _gold))),
              ]),
              _box([
                const Text('Ask for an exact amount (optional)', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                TextField(
                  controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                  style: const TextStyle(color: Colors.white, fontSize: 16), onChanged: (_) => setState(() {}),
                  decoration: _dec('Amount', prefix: '₦ ', error: _amountOk ? null : 'Between ${_naira(_n(d['minAmount']))} and ${_naira(_max)}${_money == null ? '' : ' from abroad'}')),
                const SizedBox(height: 10),
                if (_list(d['currencies']).isNotEmpty) ...[ // XAME_LINK_CURRENCY_V1
                  SearchPick<String>(
                    value: _amount.text.isEmpty ? null : _money == null ? '' : _cur, title: 'Show the amount in', hint: 'Type the amount in naira first',
                    decoration: _dec('Paying from abroad? Choose the currency'),
                    items: [const PickItem<String>('', 'Naira only', subtitle: 'The payer is in Nigeria', leading: '🇳🇬'),
                      for (final c in _list(d['currencies'])) PickItem<String>(_s(c['code']), '${_s(c['name'])} (${_s(c['code'])})', subtitle: _s(c['where']), leading: _s(c['flag']))],
                    onChanged: _amount.text.isEmpty ? null : (v) { setState(() => _cur = v); _get(); },
                  ),
                  if (_about.isNotEmpty) _equal(_money!),
                  const SizedBox(height: 10),
                ],
                TextField(controller: _for, maxLength: 80, style: const TextStyle(color: Colors.white), onChanged: (_) => setState(() {}), decoration: _dec('What is it for?')),
                const SizedBox(height: 8),
                Text('The code and link change as you type. The person who pays adds a ${_n(d['feePercent'])}% fee, so you receive the full amount. ${d['foreign'] == true ? 'For a card from outside Nigeria the fee is ${_n(d['foreignFeePercent'])}%, and the money reaches you in about ${_plain(_n(d['holdDays']))} working days.' : 'Cards from outside Nigeria cost more, and that is taken from what you receive.'}',
                    style: const TextStyle(color: _muted, fontSize: 12, height: 1.4)),
              ]),
              if (_list(d['payments']).isNotEmpty) _box([
                const Text('Paid with your link', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                for (final p in _list(d['payments'])) Padding(padding: const EdgeInsets.only(top: 12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_s(p['from']), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                    if (_s(p['note']).isNotEmpty) Text(_s(p['note']), style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                    Text(_when(p['date']), style: const TextStyle(color: _muted, fontSize: 12)),
                  ])),
                  const SizedBox(width: 10),
                  Text(_naira(_n(p['amount'])), style: const TextStyle(color: _gold, fontSize: 14, fontWeight: FontWeight.w700)),
                ])),
              ]),
            ]))),
    );
  }

  String _when(dynamic v) { final t = DateTime.tryParse(_s(v)); return t == null ? '' : DateFormat('d MMM yyyy, HH:mm').format(t.toLocal()); }
}
