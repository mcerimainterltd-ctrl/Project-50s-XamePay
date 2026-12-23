// lib/screens/investors_screen.dart
// XAMEPAY_INVESTORS_UI_V1: investor opportunities. Shows offers and records interest; no money is taken here.
// The button stays hidden until the server makes it visible.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../core/services/auth_service.dart';

const _bg = Color(0xFF04231B);
const _card = Color(0xFF0A3327);
const _muted = Color(0xFF8FB5A5);
const _gold = Color(0xFFE6C978);
const _green = Color(0xFF0FA66F);
const _red = Color(0xFFFF8A80);

typedef _Json = Map<String, dynamic>;

String _naira(num v) => '₦${NumberFormat('#,##0.00', 'en_US').format(v)}';
num _n(dynamic v) => v is num ? v : 0;
String _s(dynamic v) => '${v ?? ''}';
String _date(dynamic iso) {
  final d = DateTime.tryParse(_s(iso));
  return d == null ? '' : DateFormat('d MMM yyyy').format(d.toLocal());
}
Color _riskColor(String r) => r == 'Low' ? _green : r == 'Medium' ? _gold : _red;

class _Api {
  final String serverUrl, userId;
  const _Api(this.serverUrl, this.userId);

  Future<_Json> list() async {
    final r = await http.get(
      Uri.parse('$serverUrl/api/wallet/investors').replace(queryParameters: {'userId': userId}),
      headers: await AuthService().authenticatedHeaders(),
    ).timeout(const Duration(seconds: 15));
    return _Json.from(jsonDecode(r.body) as Map);
  }

  Future<_Json> interest(_Json body) async {
    final r = await http.post(
      Uri.parse('$serverUrl/api/wallet/investors/interest'),
      headers: await AuthService().authenticatedHeaders(),
      body: jsonEncode({'userId': userId, ...body}),
    ).timeout(const Duration(seconds: 20));
    return _Json.from(jsonDecode(r.body) as Map);
  }
}

AppBar _bar(String title) => AppBar(
      backgroundColor: _card,
      foregroundColor: Colors.white,
      elevation: 0,
      title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
    );

Widget _box(List<Widget> children) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );

Widget _heading(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
    );

Widget _line(String a, String b, {Color color = Colors.white}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a, style: const TextStyle(color: _muted, fontSize: 13)),
        const SizedBox(width: 12),
        Expanded(child: Text(b, textAlign: TextAlign.right, style: TextStyle(color: color, fontSize: 13))),
      ]),
    );

// Button on the wallet card. Draws nothing unless the server says this user can see the section.
class InvestorsEntry extends StatefulWidget {
  final String serverUrl, userId, refreshKey;
  const InvestorsEntry({super.key, required this.serverUrl, required this.userId, required this.refreshKey});
  @override
  State<InvestorsEntry> createState() => _InvestorsEntryState();
}

class _InvestorsEntryState extends State<InvestorsEntry> {
  bool _visible = false;

  @override
  void initState() { super.initState(); _check(); }

  @override
  void didUpdateWidget(InvestorsEntry old) {
    super.didUpdateWidget(old);
    if (old.refreshKey != widget.refreshKey || old.userId != widget.userId) _check();
  }

  Future<void> _check() async {
    if (widget.userId.isEmpty) return;
    try {
      final d = await _Api(widget.serverUrl, widget.userId).list();
      if (mounted && d['success'] == true) setState(() => _visible = d['visible'] == true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => InvestorsScreen(serverUrl: widget.serverUrl, userId: widget.userId))),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0x33FFFFFF),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0x80E6C978)),
          ),
          child: const Text('📈 Investor Opportunities',
              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

class InvestorsScreen extends StatefulWidget {
  final String serverUrl, userId;
  const InvestorsScreen({super.key, required this.serverUrl, required this.userId});
  @override
  State<InvestorsScreen> createState() => _InvestorsScreenState();
}

class _InvestorsScreenState extends State<InvestorsScreen> {
  late final _Api _api = _Api(widget.serverUrl, widget.userId);
  _Json? _data;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final d = await _api.list();
      if (!mounted) return;
      setState(() {
        if (d['success'] == true) { _data = d; _error = null; }
        else { _error = _s(d['message'] ?? 'Could not load the opportunities.'); }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load the opportunities. Check your connection.');
    }
  }

  Future<void> _open(_Json item) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _DetailPage(api: _api, item: item)));
    await _load();
  }

  Widget _tile(_Json x) => GestureDetector(
        onTap: () => _open(x),
        child: _box([
          Row(children: [
            Expanded(child: Text(_s(x['title']),
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
            const Icon(Icons.chevron_right, color: _muted),
          ]),
          const SizedBox(height: 4),
          Text(_s(x['summary']), style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4)),
          _line('Offered by', _s(x['provider'])),
          _line('Risk', _s(x['risk']), color: _riskColor(_s(x['risk']))),
          if (_n(x['myAmount']) > 0) _line('You are interested in', _naira(_n(x['myAmount'])), color: _gold),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final items = ((data?['items'] as List?) ?? const []).map((e) => _Json.from(e as Map)).toList();
    final partner = _s(data?['partnerName']), number = _s(data?['partnerSecNumber']);
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Investor Opportunities'),
      body: SafeArea(
        child: data == null
            ? Center(child: _error == null
                ? const CircularProgressIndicator(color: _green)
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(padding: const EdgeInsets.all(16),
                        child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70))),
                    TextButton(onPressed: _load, child: const Text('Try again', style: TextStyle(color: _gold))),
                  ]))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  if (partner.isNotEmpty)
                    Padding(padding: const EdgeInsets.only(bottom: 8),
                        child: Text('With $partner${number.isEmpty ? '' : ' (SEC registration $number)'}',
                            style: const TextStyle(color: _muted, fontSize: 13))),
                  const Padding(padding: EdgeInsets.only(bottom: 12),
                      child: Text('Investments can lose money. This page is information, not advice. No money is taken here.',
                          style: TextStyle(color: _gold, fontSize: 13, height: 1.4))),
                  if (items.isEmpty)
                    const Padding(padding: EdgeInsets.only(top: 32),
                        child: Text('There are no open opportunities right now.',
                            textAlign: TextAlign.center, style: TextStyle(color: _muted, height: 1.5))),
                  for (final x in items) _tile(x),
                ]),
              ),
      ),
    );
  }
}

class _DetailPage extends StatefulWidget {
  final _Api api;
  final _Json item;
  const _DetailPage({required this.api, required this.item});
  @override
  State<_DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<_DetailPage> {
  late num _mine = _n(widget.item['myAmount']);
  late final _amount = TextEditingController(
      text: _mine > 0 ? (_mine == _mine.roundToDouble() ? _mine.toStringAsFixed(0) : _mine.toStringAsFixed(2)) : '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() { _amount.dispose(); super.dispose(); }

  Future<void> _send({bool remove = false}) async {
    final least = _n(widget.item['minAmount']) > 0 ? _n(widget.item['minAmount']) : 1;
    final value = double.tryParse(_amount.text) ?? 0;
    if (!remove && value < least) { setState(() => _error = 'Enter an amount of ${_naira(least)} or more.'); return; }
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    _Json? r;
    try {
      r = await widget.api.interest({'id': widget.item['id'], if (remove) 'remove': true else 'amount': value});
    } catch (_) {}
    if (!mounted) return;
    final ok = r != null && r['success'] == true;
    final problem = r == null ? 'Connection lost. Please try again.' : _s(r['message'] ?? 'Could not save this.');
    setState(() {
      _busy = false;
      if (ok) {
        _mine = remove ? 0 : value;
        if (remove) _amount.clear();
      } else {
        _error = problem;
      }
    });
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(remove ? 'Your interest has been removed.' : 'Thank you. We have noted your interest.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.item, risk = _s(x['risk']);
    final least = _n(x['minAmount']);
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Opportunity'),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(_s(x['title']), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          _box([
            _line('Offered by', _s(x['provider'])),
            _line('SEC registration', _s(x['secNumber']).isEmpty ? 'Not provided' : _s(x['secNumber']),
                color: _s(x['secNumber']).isEmpty ? _red : Colors.white),
            _line('Risk', risk, color: _riskColor(risk)),
            if (_s(x['returns']).isNotEmpty) _line('What it may pay', _s(x['returns'])),
            if (_s(x['duration']).isNotEmpty) _line('Money tied up for', _s(x['duration'])),
            if (least > 0) _line('Lowest amount', _naira(least)),
            if (x['closesAt'] != null) _line('Closes', _date(x['closesAt'])),
          ]),
          _box([
            _heading('What could go wrong'),
            Text(_s(x['riskNote']), style: const TextStyle(color: _gold, fontSize: 14, height: 1.5)),
          ]),
          _box([
            _heading('Details'),
            Text(_s(x['details']), style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.5)),
          ]),
          _box([
            _heading(_mine > 0 ? 'You are interested in ${_naira(_mine)}' : 'Are you interested?'),
            const Text('Tell us how much you might invest. This is not a commitment, and nothing leaves your wallet. '
                'XamePay or the provider may contact you about it.',
                style: TextStyle(color: _muted, fontSize: 13, height: 1.4)),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
              onChanged: (_) { if (_error != null) setState(() => _error = null); },
              style: const TextStyle(color: Colors.white, fontSize: 18),
              decoration: const InputDecoration(
                filled: true,
                fillColor: _bg,
                labelText: 'Amount you might invest',
                labelStyle: TextStyle(color: _muted),
                prefixText: '₦ ',
                prefixStyle: TextStyle(color: Colors.white, fontSize: 18),
              ),
            ),
            if (_error != null)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: _red))),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : () => _send(),
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : Text(_mine > 0 ? 'Update my interest' : 'I\'m interested', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (_mine > 0)
              Center(child: TextButton(
                onPressed: _busy ? null : () => _send(remove: true),
                child: const Text('Remove my interest', style: TextStyle(color: _red)),
              )),
          ]),
        ]),
      ),
    );
  }
}
