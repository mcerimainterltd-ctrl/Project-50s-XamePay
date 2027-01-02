// lib/screens/recent_numbers.dart
// XAMEPAY_RECENT_NUMBERS_UI_V1: the phone number box for airtime and data, with a list of numbers recharged before.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/services/auth_service.dart';
import 'search_picker.dart'; // XAMEPAY_LIST_SEARCH_V1

const _card = Color(0xFF0A3327);
const _muted = Color(0xFF8FB5A5);
const _teal = Color(0xFF0FA66F);

class _Entry {
  final String phone, network;
  final bool me;
  const _Entry(this.phone, this.network, this.me);
}

String _pretty(String p) =>
    p.length == 11 && p.startsWith('0') ? '${p.substring(0, 4)} ${p.substring(4, 7)} ${p.substring(7)}' : p;

class RecentNumbersField extends StatefulWidget {
  final TextEditingController controller;
  final String serverUrl, userId, country;
  final int refresh; // a new value loads the list again, for example after a purchase
  final String Function(String networkId) networkName;
  final void Function(String text) onChanged;
  final void Function(String phone, String networkId) onPick;
  const RecentNumbersField({super.key, required this.controller, required this.serverUrl,
      required this.userId, required this.country, required this.refresh,
      required this.networkName, required this.onChanged, required this.onPick});
  @override State<RecentNumbersField> createState() => _RecentNumbersFieldState();
}

class _RecentNumbersFieldState extends State<RecentNumbersField> {
  List<_Entry> _items = [];
  bool _open = false;
  String _query = ''; // XAMEPAY_LIST_SEARCH_V1
  List<_Entry> get _hits => _items.where((e) => searchFits(_query, '${e.phone} ${_pretty(e.phone)} ${widget.networkName(e.network)} ${e.me ? 'me' : ''}')).toList();
  int _tok = 0;

  @override void initState() { super.initState(); _load(); }

  @override void didUpdateWidget(RecentNumbersField old) {
    super.didUpdateWidget(old);
    if (old.country != widget.country || old.userId != widget.userId) { _items = []; _open = false; _load(); }
    else if (old.refresh != widget.refresh) { _load(); }
  }

  Future<void> _load() async {
    final tok = ++_tok;
    try {
      final r = await http.get(
        Uri.parse('${widget.serverUrl}/api/wallet/recent-numbers')
            .replace(queryParameters: {'userId': widget.userId, 'country': widget.country}),
        headers: await AuthService().authenticatedHeaders(),
      ).timeout(const Duration(seconds: 15));
      final d = jsonDecode(r.body);
      if (!mounted || tok != _tok || d is! Map || d['success'] != true) return;
      final me = d['me'];
      final list = d['numbers'];
      setState(() {
        _items = [
          if (me is Map) _Entry('${me['phone'] ?? ''}', '${me['network'] ?? ''}', true),
          if (list is List)
            for (final n in list)
              if (n is Map) _Entry('${n['phone'] ?? ''}', '${n['network'] ?? ''}', false),
        ];
        if (_items.isEmpty) _open = false;
      });
    } catch (_) {} // the box still works without the list
  }

  void _pick(_Entry e) {
    FocusScope.of(context).unfocus();
    widget.controller.text = e.phone;
    setState(() => _open = false);
    widget.onPick(e.phone, e.network);
  }

  Future<void> _remove(_Entry e) async {
    final before = _items;
    setState(() {
      _items = _items.where((x) => x != e).toList();
      if (_items.isEmpty) _open = false;
    });
    var ok = false;
    try {
      final r = await http.post(
        Uri.parse('${widget.serverUrl}/api/wallet/recent-numbers/remove'),
        headers: await AuthService().authenticatedHeaders(),
        body: jsonEncode({'userId': widget.userId, 'country': widget.country, 'phone': e.phone}),
      ).timeout(const Duration(seconds: 15));
      final d = jsonDecode(r.body);
      ok = d is Map && d['success'] == true;
    } catch (_) {}
    if (ok || !mounted) return;
    setState(() => _items = before);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not remove that number. Please try again.'), behavior: SnackBarBehavior.floating));
  }

  Widget _tag(String text, {bool me = false}) => Container(
    margin: const EdgeInsets.only(left: 8),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10),
        border: Border.all(color: me ? _teal : Colors.white24)),
    child: Text(text, style: TextStyle(color: me ? _teal : _muted, fontSize: 11, fontWeight: FontWeight.w600)),
  );

  Widget _row(_Entry e) {
    final name = widget.networkName(e.network);
    return InkWell(
      onTap: () => _pick(e),
      child: SizedBox(height: 50, child: Row(children: [
        const SizedBox(width: 16),
        Expanded(child: Row(children: [
          Flexible(child: Text(_pretty(e.phone), overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 15))),
          if (name.isNotEmpty) _tag(name),
          if (e.me) _tag('Me', me: true),
        ])),
        if (!e.me) IconButton(
          tooltip: 'Remove this number',
          icon: const Icon(Icons.close, color: _muted, size: 18),
          onPressed: () => _remove(e),
        ),
      ])),
    );
  }

  OutlineInputBorder _line(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c));

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    TextField(
      controller: widget.controller, keyboardType: TextInputType.phone,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      onChanged: widget.onChanged,
      decoration: InputDecoration(
        hintText: 'Enter phone number',
        hintStyle: const TextStyle(color: _muted, fontSize: 14),
        filled: true, fillColor: _card,
        border: _line(Colors.white12), enabledBorder: _line(Colors.white12), focusedBorder: _line(_teal),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        suffixIcon: _items.isEmpty ? null : IconButton(
          tooltip: _open ? 'Hide recent numbers' : 'Show recent numbers',
          icon: Icon(_open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: _muted),
          onPressed: () { FocusScope.of(context).unfocus(); setState(() { _open = !_open; _query = ''; }); if (_open) _load(); },
        ),
      ),
    ),
    if (_open) Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: _card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white12)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          if (_items.length > 3 || _query.isNotEmpty) Padding(padding: const EdgeInsets.all(10),
              child: ListSearchBox(hint: 'Search numbers', initial: _query, onChanged: (v) => setState(() => _query = v))),
          if (_hits.isEmpty) nothingFound,
          for (var i = 0; i < _hits.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Colors.white12),
            _row(_hits[i]),
          ],
        ]),
      ),
    ),
  ]);
}
