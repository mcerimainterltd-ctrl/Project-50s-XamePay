// lib/screens/kolo_screen.dart
// XAMEPAY_KOLO_UI_V1: personal savings ("Kolo"). Create a savings, add money (XamePay keeps a fee shown first),
// and cash out. The button stays hidden until the server makes it visible.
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
String _s(dynamic v) => '${v ?? ''}';
num _n(dynamic v) => v is num ? v : 0;
String _naira(num v) => '₦${NumberFormat('#,##0.00', 'en_US').format(v)}';
String _date(dynamic iso) { final d = DateTime.tryParse(_s(iso)); return d == null ? '' : DateFormat('d MMM yyyy').format(d.toLocal()); }
String _modeLabel(String m) => m == 'anytime' ? 'Withdraw anytime' : m == 'date' ? 'Locked until a date' : 'Locked until a target';
String _cadenceLabel(String c) => c == 'daily' ? 'Auto-saves every day' : c == 'weekly' ? 'Auto-saves every week' : c == 'monthly' ? 'Auto-saves every month' : 'You add money yourself';

class _Api {
  final String serverUrl, userId;
  const _Api(this.serverUrl, this.userId);
  Future<_Json> load() async {
    final r = await http.get(
      Uri.parse('$serverUrl/api/wallet/kolo').replace(queryParameters: {'userId': userId}),
      headers: await AuthService().authenticatedHeaders(),
    ).timeout(const Duration(seconds: 15));
    return _Json.from(jsonDecode(r.body) as Map);
  }
  Future<_Json> post(String action, _Json body) async {
    final r = await http.post(
      Uri.parse('$serverUrl/api/wallet/kolo/$action'),
      headers: await AuthService().authenticatedHeaders(),
      body: jsonEncode({'userId': userId, ...body}),
    ).timeout(const Duration(seconds: 25));
    return _Json.from(jsonDecode(r.body) as Map);
  }
}

Future<String?> _askPin(BuildContext context, String title, String message) {
  var pin = '';
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: _card,
      title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 17)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(message, style: const TextStyle(color: Colors.white70, fontSize: 14)),
        const SizedBox(height: 12),
        TextField(
          autofocus: true, obscureText: true, maxLength: 6,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (v) => pin = v,
          style: const TextStyle(color: Colors.white, fontSize: 20, letterSpacing: 8),
          decoration: const InputDecoration(filled: false, counterText: '', labelText: 'Transaction PIN',
              labelStyle: TextStyle(color: _muted, letterSpacing: 0, fontSize: 14)),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black),
          onPressed: () { if (pin.length >= 4) Navigator.pop(ctx, pin); },
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
}

AppBar _bar(String t) => AppBar(backgroundColor: _card, foregroundColor: Colors.white, elevation: 0,
    title: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)));
Widget _box(List<Widget> c) => Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: c));
Widget _line(String a, String b, {Color color = Colors.white}) => Padding(padding: const EdgeInsets.only(top: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(a, style: const TextStyle(color: _muted, fontSize: 13)),
      const SizedBox(width: 12),
      Expanded(child: Text(b, textAlign: TextAlign.right, style: TextStyle(color: color, fontSize: 13))),
    ]));

// Button on the wallet card. Draws nothing unless the server says this user can see the section.
class KoloEntry extends StatefulWidget { // XAMEPAY_CARD_ROW_V1: must sit directly in a Row
  final String serverUrl, userId, refreshKey;
  final ValueChanged<bool> onVisible;
  const KoloEntry({super.key, required this.serverUrl, required this.userId, required this.refreshKey, required this.onVisible});
  @override
  State<KoloEntry> createState() => _KoloEntryState();
}

class _KoloEntryState extends State<KoloEntry> {
  bool _visible = false;
  @override
  void initState() { super.initState(); _check(); }
  @override
  void didUpdateWidget(KoloEntry old) { super.didUpdateWidget(old); if (old.refreshKey != widget.refreshKey || old.userId != widget.userId) _check(); }
  Future<void> _check() async {
    if (widget.userId.isEmpty) return;
    try {
      final d = await _Api(widget.serverUrl, widget.userId).load();
      if (mounted && d['success'] == true) { setState(() => _visible = d['visible'] == true); widget.onVisible(_visible); }
    } catch (_) {}
  }
  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Expanded(
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KoloScreen(serverUrl: widget.serverUrl, userId: widget.userId))),
        child: Container(
          width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0x80E6C978))),
          child: const Text('🐷 Kolo', maxLines: 1, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

class KoloScreen extends StatefulWidget {
  final String serverUrl, userId;
  const KoloScreen({super.key, required this.serverUrl, required this.userId});
  @override
  State<KoloScreen> createState() => _KoloScreenState();
}

class _KoloScreenState extends State<KoloScreen> {
  late final _Api _api = _Api(widget.serverUrl, widget.userId);
  _Json? _data;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final d = await _api.load();
      if (!mounted) return;
      setState(() { if (d['success'] == true) { _data = d; _error = null; } else { _error = _s(d['message'] ?? 'Could not load your savings.'); } });
    } catch (_) { if (mounted) setState(() => _error = 'Could not load your savings. Check your connection.'); }
  }

  Future<void> _openCreate() async {
    final made = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _CreateKolo(api: _api, settings: _data!)));
    if (made == true) await _load();
  }

  Future<void> _openDetail(_Json k) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _KoloDetail(api: _api, item: k, settings: _data!)));
    await _load();
  }

  Widget _tile(_Json k) {
    final mode = _s(k['mode']);
    return GestureDetector(
      onTap: () => _openDetail(k),
      child: _box([
        Row(children: [
          Expanded(child: Text(_s(k['name']), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
          Text(_naira(_n(k['balance'])), style: const TextStyle(color: _gold, fontSize: 16, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        Text(_modeLabel(mode), style: const TextStyle(color: Colors.white70, fontSize: 13)),
        Text(_cadenceLabel(_s(k['cadence'])), style: const TextStyle(color: _muted, fontSize: 12)),
        if (mode == 'date' && k['targetDate'] != null) _line('Unlocks', _date(k['targetDate'])),
        if (mode == 'target' && _n(k['targetAmount']) > 0) _line('Target', _naira(_n(k['targetAmount']))),
        if (k['matured'] == true) const Padding(padding: EdgeInsets.only(top: 6),
            child: Text('Ready to withdraw', style: TextStyle(color: _green, fontSize: 13, fontWeight: FontWeight.w600))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final kolos = ((data?['kolos'] as List?) ?? const []).map((e) => _Json.from(e as Map)).toList();
    final fee = _n(data?['feePercent']);
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Kolo · My Piggy Bank'),
      floatingActionButton: data == null ? null : FloatingActionButton.extended(
        backgroundColor: _gold, foregroundColor: Colors.black, onPressed: _openCreate,
        icon: const Icon(Icons.add), label: const Text('New Kolo')),
      body: SafeArea(
        child: data == null
            ? Center(child: _error == null ? const CircularProgressIndicator(color: _green)
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(padding: const EdgeInsets.all(16), child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70))),
                    TextButton(onPressed: _load, child: const Text('Try again', style: TextStyle(color: _gold))),
                  ]))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
                  Padding(padding: const EdgeInsets.only(bottom: 12),
                      child: Text('Save on your own, locked how you choose. XamePay keeps ${fee == fee.roundToDouble() ? fee.toStringAsFixed(0) : fee.toStringAsFixed(1)}% of each amount you save.',
                          style: const TextStyle(color: _gold, fontSize: 13, height: 1.4))),
                  if (kolos.isEmpty)
                    const Padding(padding: EdgeInsets.only(top: 40),
                        child: Text('No savings yet. Tap “New Kolo” to start.', textAlign: TextAlign.center, style: TextStyle(color: _muted, height: 1.5))),
                  for (final k in kolos) _tile(k),
                ]),
              ),
      ),
    );
  }
}

class _CreateKolo extends StatefulWidget {
  final _Api api; final _Json settings;
  const _CreateKolo({required this.api, required this.settings});
  @override
  State<_CreateKolo> createState() => _CreateKoloState();
}

class _CreateKoloState extends State<_CreateKolo> {
  final _name = TextEditingController();
  final _target = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  String _mode = 'anytime';
  String _cadence = 'manual';
  DateTime? _date;
  bool _busy = false;
  String? _error;

  num get _pMin => _n(widget.settings['minSweep']);
  num get _pMax => _n(widget.settings['maxSweep']);

  @override
  void dispose() { _name.dispose(); _target.dispose(); _min.dispose(); _max.dispose(); super.dispose(); }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: now.add(const Duration(days: 1)),
        lastDate: now.add(const Duration(days: 3650)), initialDate: now.add(const Duration(days: 30)));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _create() async {
    if (_mode == 'date' && _date == null) { setState(() => _error = 'Choose the date to unlock your savings.'); return; }
    if (_mode == 'target' && (double.tryParse(_target.text) ?? 0) < _pMin) { setState(() => _error = 'Enter a target of ${_naira(_pMin)} or more.'); return; }
    if (_cadence != 'manual') {
      final mn = double.tryParse(_min.text) ?? 0, mx = double.tryParse(_max.text) ?? 0;
      if (mn < _pMin || mn > _pMax) { setState(() => _error = 'Smallest save must be between ${_naira(_pMin)} and ${_naira(_pMax)}.'); return; }
      if (mx < mn || mx > _pMax) { setState(() => _error = 'Most to take must be between ${_naira(mn)} and ${_naira(_pMax)}.'); return; }
    }
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    final body = <String, dynamic>{'name': _name.text.trim().isEmpty ? 'My Kolo' : _name.text.trim(), 'mode': _mode, 'cadence': _cadence};
    if (_mode == 'date') body['targetDate'] = _date!.toUtc().toIso8601String();
    if (_mode == 'target') body['targetAmount'] = double.tryParse(_target.text) ?? 0;
    if (_cadence != 'manual') { body['minSweep'] = double.tryParse(_min.text) ?? 0; body['maxSweep'] = double.tryParse(_max.text) ?? 0; }
    _Json? r;
    try { r = await widget.api.post('create', body); } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null && r['success'] == true) { Navigator.of(context).pop(true); }
    else { setState(() => _error = r == null ? 'Connection lost. Please try again.' : _s(r['message'] ?? 'Could not create this savings.')); }
  }

  Widget _chips(String value, List<List<String>> options, void Function(String) onPick) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in options)
          ChoiceChip(label: Text(o[1]), selected: value == o[0], selectedColor: _gold, backgroundColor: _bg,
              labelStyle: TextStyle(color: value == o[0] ? Colors.black : Colors.white, fontSize: 13),
              onSelected: _busy ? null : (_) => onPick(o[0])),
      ]);

  InputDecoration _dec(String label, {String? prefix}) => InputDecoration(filled: true, fillColor: _bg, labelText: label,
      labelStyle: const TextStyle(color: _muted), prefixText: prefix, prefixStyle: const TextStyle(color: Colors.white, fontSize: 16));

  @override
  Widget build(BuildContext context) {
    final fee = _n(widget.settings['feePercent']);
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('New Kolo'),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        _box([
          TextField(controller: _name, enabled: !_busy, maxLength: 30, style: const TextStyle(color: Colors.white),
              decoration: _dec('Name (e.g. School fees)').copyWith(counterText: '')),
          const SizedBox(height: 8),
          const Text('When can you withdraw?', style: TextStyle(color: Colors.white, fontSize: 14)),
          const SizedBox(height: 8),
          _chips(_mode, const [['anytime', 'Anytime'], ['date', 'On a set date'], ['target', 'When I reach a target']], (v) => setState(() => _mode = v)),
          if (_mode == 'date') Padding(padding: const EdgeInsets.only(top: 12), child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold)),
              icon: const Icon(Icons.calendar_today, size: 16), onPressed: _busy ? null : _pickDate,
              label: Text(_date == null ? 'Choose a date' : 'Unlocks ${DateFormat('d MMM yyyy').format(_date!)}'))),
          if (_mode == 'target') Padding(padding: const EdgeInsets.only(top: 12), child: TextField(
              controller: _target, enabled: !_busy, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
              style: const TextStyle(color: Colors.white, fontSize: 16), decoration: _dec('Target amount', prefix: '₦ '))),
        ]),
        _box([
          const Text('How often do you want to save?', style: TextStyle(color: Colors.white, fontSize: 14)),
          const Padding(padding: EdgeInsets.only(top: 4),
              child: Text('“Auto” options pull from your wallet on schedule — pick one to set your Min and Max. “Add it myself” means you top it up by hand.', style: TextStyle(color: _muted, fontSize: 12))),
          const SizedBox(height: 8),
          _chips(_cadence, const [['manual', 'Add it myself'], ['daily', 'Auto · every day'], ['weekly', 'Auto · every week'], ['monthly', 'Auto · every month']], (v) => setState(() => _cadence = v)),
          if (_cadence != 'manual') ...[
            Padding(padding: const EdgeInsets.only(top: 12), child: TextField(
                controller: _min, enabled: !_busy, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                style: const TextStyle(color: Colors.white, fontSize: 16), decoration: _dec('Smallest to save each time', prefix: '₦ '))),
            Padding(padding: const EdgeInsets.only(top: 12), child: TextField(
                controller: _max, enabled: !_busy, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                style: const TextStyle(color: Colors.white, fontSize: 16), decoration: _dec('Most to take from wallet', prefix: '₦ '))),
            Padding(padding: const EdgeInsets.only(top: 6),
                child: Text('Each auto-save takes up to your “Most”, never less than your “Smallest”. Allowed range: ${_naira(_pMin)}–${_naira(_pMax)}.', style: const TextStyle(color: _muted, fontSize: 12))),
          ],
        ]),
        Padding(padding: const EdgeInsets.only(bottom: 12),
            child: Text('XamePay keeps ${fee == fee.roundToDouble() ? fee.toStringAsFixed(0) : fee.toStringAsFixed(1)}% of each amount you save. Your money stays yours and can lose nothing sitting here.',
                style: const TextStyle(color: _gold, fontSize: 13, height: 1.4))),
        // XAMEPAY_KOLO_FIRST_SAVE_NOTE_V1: the server takes the first auto-save as soon as the Kolo is opened.
        if (_cadence != 'manual') const Padding(padding: EdgeInsets.only(bottom: 12),
            child: Text('Your first save is taken now, up to your “Most”. After that, saves are taken at 9:00 am on each due day. If your wallet is below your “Smallest”, we try every hour, one save at a time, until every missed save is made.',
                style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4))),
        if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: const TextStyle(color: _red))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
          onPressed: _busy ? null : _create,
          child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
              : const Text('Create', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ])),
    );
  }
}

class _KoloDetail extends StatefulWidget {
  final _Api api; final _Json item; final _Json settings;
  const _KoloDetail({required this.api, required this.item, required this.settings});
  @override
  State<_KoloDetail> createState() => _KoloDetailState();
}

class _KoloDetailState extends State<_KoloDetail> {
  late _Json _k = widget.item;
  final _amount = TextEditingController();
  bool _busy = false;
  String? _error;

  num get _fee => _n(widget.settings['feePercent']);
  num get _breakFee => _n(widget.settings['earlyBreakFeePercent']);
  num get _max => _n(widget.settings['maxSweep']);

  @override
  void dispose() { _amount.dispose(); super.dispose(); }

  void _say(String t) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t))); }

  Future<void> _refresh() async {
    try {
      final d = await widget.api.load();
      if (!mounted || d['success'] != true) return;
      final list = ((d['kolos'] as List?) ?? const []).map((e) => _Json.from(e as Map));
      final here = list.where((x) => x['id'] == _k['id']);
      if (here.isNotEmpty) setState(() => _k = here.first);
      else if (mounted) Navigator.of(context).pop();
    } catch (_) {}
  }

  Future<void> _add() async {
    final value = double.tryParse(_amount.text) ?? 0;
    if (value < 1) { setState(() => _error = 'Enter an amount to save.'); return; }
    if (value > _max) { setState(() => _error = 'The most you can save at once is ${_naira(_max)}.'); return; }
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    _Json? r;
    try { r = await widget.api.post('deposit', {'id': _k['id'], 'amount': value}); } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null && r['success'] == true) { _amount.clear(); _say('Saved. ${_naira(_n(r['added']))} added to your Kolo.'); await _refresh(); }
    else { setState(() => _error = r == null ? 'Connection lost. Please try again.' : _s(r['message'] ?? 'Could not save that.')); }
  }

  Future<void> _cashOut() async {
    final locked = _s(_k['mode']) != 'anytime';
    final matured = _k['matured'] == true;
    final early = locked && !matured;
    final msg = early && _breakFee > 0
        ? 'This savings is still locked. Breaking it early costs ${_breakFee == _breakFee.roundToDouble() ? _breakFee.toStringAsFixed(0) : _breakFee.toStringAsFixed(1)}% of ${_naira(_n(_k['balance']))}. Enter your PIN to continue.'
        : early
            ? 'This savings is still locked, but you can withdraw it. Enter your PIN to continue.'
            : 'Move ${_naira(_n(_k['balance']))} back to your wallet. Enter your PIN to continue.';
    final pin = await _askPin(context, 'Cash out', msg);
    if (pin == null || !mounted) return;
    setState(() { _busy = true; _error = null; });
    _Json? r;
    try { r = await widget.api.post('withdraw', {'id': _k['id'], 'pin': pin}); } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null && r['success'] == true) { _say('${_naira(_n(r['cashedOut']))} is back in your wallet.'); Navigator.of(context).pop(); }
    else { setState(() => _error = r == null ? 'Connection lost. Please try again.' : _s(r['message'] ?? 'Could not cash out.')); }
  }

  Future<void> _editKolo() async {
    final k = _k;
    final auto = _s(k['cadence']) != 'manual';
    final name = TextEditingController(text: _s(k['name']));
    final mn = TextEditingController(text: _n(k['minSweep']) > 0 ? '${_n(k['minSweep'])}' : '');
    final mx = TextEditingController(text: _n(k['maxSweep']) > 0 ? '${_n(k['maxSweep'])}' : '');
    final pMin = _n(widget.settings['minSweep']), pMax = _n(widget.settings['maxSweep']);
    InputDecoration dec(String l, {String? p}) => InputDecoration(labelText: l, labelStyle: const TextStyle(color: _muted), counterText: '',
        prefixText: p, prefixStyle: const TextStyle(color: Colors.white));
    final nums = [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))];
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: _card,
      title: const Text('Edit savings', style: TextStyle(color: Colors.white, fontSize: 17)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, maxLength: 30, style: const TextStyle(color: Colors.white), decoration: dec('Name')),
        if (auto) ...[
          TextField(controller: mn, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: nums,
              style: const TextStyle(color: Colors.white), decoration: dec('Smallest to save', p: '₦ ')),
          TextField(controller: mx, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: nums,
              style: const TextStyle(color: Colors.white), decoration: dec('Most to take from wallet', p: '₦ ')),
          Padding(padding: const EdgeInsets.only(top: 8),
              child: Text('Allowed range: ${_naira(pMin)}–${_naira(pMax)}.', style: const TextStyle(color: _muted, fontSize: 12))),
        ],
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
      ],
    ));
    final body = <String, dynamic>{'id': _k['id'], 'name': name.text.trim()};
    if (auto) { body['minSweep'] = double.tryParse(mn.text) ?? 0; body['maxSweep'] = double.tryParse(mx.text) ?? 0; }
    name.dispose(); mn.dispose(); mx.dispose();
    if (ok != true || !mounted) return;
    setState(() { _busy = true; _error = null; });
    _Json? r;
    try { r = await widget.api.post('update', body); } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null && r['success'] == true) { _say('Saved.'); await _refresh(); }
    else { setState(() => _error = r == null ? 'Connection lost. Please try again.' : _s(r['message'] ?? 'Could not update this savings.')); }
  }

  // XAMEPAY_KOLO_CATCHUP_UI_V1
  Future<void> _skipMissed() async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: _card,
      title: const Text('Skip missed saves?', style: TextStyle(color: Colors.white, fontSize: 17)),
      content: const Text('They will not be taken from your wallet. Your next normal save stays as planned.', style: TextStyle(color: Colors.white70, fontSize: 14)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(ctx, true), child: const Text('Skip them')),
      ],
    ));
    if (ok != true || !mounted) return;
    setState(() { _busy = true; _error = null; });
    _Json? r;
    try { r = await widget.api.post('skip-missed', {'id': _k['id']}); } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null && r['success'] == true) { _say('Missed saves skipped.'); await _refresh(); }
    else { setState(() => _error = r == null ? 'Connection lost. Please try again.' : _s(r['message'] ?? 'Could not do that right now.')); }
  }

  Future<void> _deleteKolo() async {
    if (_n(_k['balance']) > 0) { _say('This Kolo still has money. Cash it out first.'); return; }
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: _card,
      title: const Text('Delete this Kolo?', style: TextStyle(color: Colors.white, fontSize: 17)),
      content: Text('“${_s(_k['name'])}” will be removed. This cannot be undone.', style: const TextStyle(color: Colors.white70, fontSize: 14)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: _red, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
      ],
    ));
    if (ok != true || !mounted) return;
    setState(() { _busy = true; _error = null; });
    _Json? r;
    try { r = await widget.api.post('delete', {'id': _k['id']}); } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null && r['success'] == true) { _say('Deleted.'); Navigator.of(context).pop(); }
    else { setState(() => _error = r == null ? 'Connection lost. Please try again.' : _s(r['message'] ?? 'Could not delete this savings.')); }
  }

  @override
  Widget build(BuildContext context) {
    final k = _k, mode = _s(k['mode']), typed = double.tryParse(_amount.text) ?? 0;
    final matured = k['matured'] == true, canWithdraw = k['canWithdraw'] == true;
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar(_s(k['name'])),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        _box([
          Center(child: Text(_naira(_n(k['balance'])), style: const TextStyle(color: _gold, fontSize: 28, fontWeight: FontWeight.w700))),
          const SizedBox(height: 4),
          const Center(child: Text('in this Kolo', style: TextStyle(color: _muted, fontSize: 12))),
          const SizedBox(height: 12),
          _line('Rule', _modeLabel(mode)),
          _line('Saving', _cadenceLabel(_s(k['cadence']))),
          if (_s(k['cadence']) != 'manual') _line('Auto-save', '${_naira(_n(k['minSweep']))} – ${_naira(_n(k['maxSweep']))}'),
          if (_s(k['cadence']) != 'manual' && k['nextSweepAt'] != null) _line('Next save', '${_date(k['nextSweepAt'])}, 9:00 am'),
          if (_n(k['missed']) > 0) ...[
            _line('Missed saves', '${_n(k['missed']).toInt()}', color: _red),
            const Padding(padding: EdgeInsets.only(bottom: 4),
                child: Text('Add money to your wallet. We try every hour, one save at a time, until all are made.', style: TextStyle(color: _muted, fontSize: 12))),
            Align(alignment: Alignment.centerLeft, child: TextButton(
                style: TextButton.styleFrom(foregroundColor: _gold, padding: EdgeInsets.zero),
                onPressed: _busy ? null : _skipMissed, child: const Text('Skip missed saves'))),
          ],
          if (mode == 'date' && k['targetDate'] != null) _line('Unlocks', _date(k['targetDate'])),
          if (mode == 'target' && _n(k['targetAmount']) > 0) _line('Target', _naira(_n(k['targetAmount']))),
          _line('Saved so far', _naira(_n(k['totalSaved']))),
          _line('Fees so far', _naira(_n(k['totalFees']))),
          if (matured) _line('Status', 'Ready to withdraw', color: _green),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: _gold, padding: EdgeInsets.zero),
            icon: const Icon(Icons.edit, size: 16),
            onPressed: _busy ? null : _editKolo,
            label: Text(_s(k['cadence']) == 'manual' ? 'Edit name' : 'Edit name & limits'))),
        ]),
        _box([
          const Text('Add money', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _amount, enabled: !_busy,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
            onChanged: (_) => setState(() => _error = null),
            style: const TextStyle(color: Colors.white, fontSize: 18),
            decoration: const InputDecoration(filled: true, fillColor: _bg, labelText: 'Amount to save',
                labelStyle: TextStyle(color: _muted), prefixText: '₦ ', prefixStyle: TextStyle(color: Colors.white, fontSize: 18)),
          ),
          if (typed > 0) ...[
            _line('Fee (${_fee == _fee.roundToDouble() ? _fee.toStringAsFixed(0) : _fee.toStringAsFixed(1)}%)', _naira(typed * _fee / 100), color: _muted),
            _line('Added to your Kolo', _naira(typed - typed * _fee / 100), color: _gold),
          ],
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(46)),
            onPressed: _busy ? null : _add,
            child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                : const Text('Save money', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
        if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: const TextStyle(color: _red))),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
              foregroundColor: canWithdraw ? _gold : _red, side: BorderSide(color: canWithdraw ? _gold : _red), minimumSize: const Size.fromHeight(48)),
          onPressed: _busy ? null : _cashOut,
          child: Text(canWithdraw ? 'Cash out to my wallet' : 'Break early and cash out'),
        ),
        if (!canWithdraw) Padding(padding: const EdgeInsets.only(top: 8),
            child: Text(mode == 'date' ? 'Locked until ${_date(k['targetDate'])}.' : 'Locked until you reach ${_naira(_n(k['targetAmount']))}.',
                textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 12))),
        const SizedBox(height: 10),
        Center(child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: _red),
          icon: const Icon(Icons.delete_outline, size: 18),
          onPressed: _busy ? null : _deleteKolo,
          label: const Text('Delete this Kolo'))),
      ])),
    );
  }
}
