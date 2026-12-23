// lib/screens/fixed_deposit_screen.dart
// XAMEPAY_FIXED_DEPOSIT_UI_V1: Fixed Deposit entry button, list and opening form.
// Rates, durations and limits come from the server. The button stays hidden until the server makes it visible.
import 'dart:convert';
import 'dart:math';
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

String _naira(num v) => '₦${NumberFormat('#,##0.00', 'en_US').format(v)}';
String _rate(num v) => '${NumberFormat('0.##', 'en_US').format(v)}%';
String _date(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  return d == null ? '' : DateFormat('d MMM yyyy').format(d.toLocal());
}

// XAMEPAY_FIXED_DEPOSIT_NAMES_UI_V1: quick choices; users can also type their own name.
const _nameIdeas = {
  'School fees': '🎓',
  'Building project': '🏠',
  'Rent': '🔑',
  'Business': '💼',
  'Emergency': '🚑',
};
String _titled(String name) => name.isEmpty ? '🏦 Fixed Deposit' : '${_nameIdeas[name] ?? '🏦'} $name';

Future<String?> _askName(BuildContext context, String current) {
  var name = current;
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: _card,
      title: const Text('Name this deposit', style: TextStyle(color: Colors.white, fontSize: 17)),
      content: TextFormField(
        initialValue: current,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (v) => name = v,
        style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(
          filled: false,
          hintText: 'For example, School fees',
          hintStyle: TextStyle(color: _muted),
          counterStyle: TextStyle(color: _muted),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black),
          onPressed: () => Navigator.pop(ctx, name.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

String _days(num n) => n == 1 ? '1 day' : '$n days';

class _Api {
  final String serverUrl, userId;
  const _Api(this.serverUrl, this.userId);

  Future<Map<String, dynamic>> load() async {
    final r = await http.get(
      Uri.parse('$serverUrl/api/wallet/fixed-deposit')
          .replace(queryParameters: {'userId': userId}),
      headers: await AuthService().authenticatedHeaders(),
    ).timeout(const Duration(seconds: 15));
    return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
  }

  Future<Map<String, dynamic>> post(String action, Map<String, dynamic> body) async {
    final r = await http.post(
      Uri.parse('$serverUrl/api/wallet/fixed-deposit/$action'),
      headers: await AuthService().authenticatedHeaders(),
      body: jsonEncode({'userId': userId, ...body}),
    ).timeout(const Duration(seconds: 25));
    return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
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
          autofocus: true,
          obscureText: true,
          maxLength: 6,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (v) => pin = v,
          style: const TextStyle(color: Colors.white, fontSize: 20, letterSpacing: 8),
          decoration: const InputDecoration(
            filled: false,
            counterText: '',
            labelText: 'Transaction PIN',
            labelStyle: TextStyle(color: _muted, letterSpacing: 0, fontSize: 14),
          ),
        ),
      ]),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black),
          onPressed: () { if (pin.length >= 4) Navigator.pop(ctx, pin); },
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
}

// Button on the wallet card. Draws nothing unless the server says this user can see Fixed Deposit.
class FixedDepositEntry extends StatefulWidget { // XAMEPAY_CARD_ROW_V1: must sit directly in a Row
  final String serverUrl, userId, refreshKey;
  final ValueChanged<bool> onVisible;
  final Future<void> Function() onChanged;
  const FixedDepositEntry({super.key, required this.serverUrl, required this.userId,
      required this.refreshKey, required this.onChanged, required this.onVisible});
  @override
  State<FixedDepositEntry> createState() => _FixedDepositEntryState();
}

class _FixedDepositEntryState extends State<FixedDepositEntry> {
  bool _visible = false;

  @override
  void initState() { super.initState(); _check(); }

  @override
  void didUpdateWidget(FixedDepositEntry old) {
    super.didUpdateWidget(old);
    if (old.refreshKey != widget.refreshKey || old.userId != widget.userId) _check();
  }

  Future<void> _check() async {
    if (widget.userId.isEmpty) return;
    try {
      final d = await _Api(widget.serverUrl, widget.userId).load();
      if (mounted && d['success'] == true) {
        setState(() => _visible = d['visible'] == true);
        widget.onVisible(_visible);
      }
    } catch (_) {}
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => FixedDepositScreen(serverUrl: widget.serverUrl, userId: widget.userId)));
    await widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Expanded(
      child: GestureDetector(
        onTap: _open,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0x33FFFFFF),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0x80E6C978)),
          ),
          child: const Text('🏦 Save', maxLines: 1,
              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

class FixedDepositScreen extends StatefulWidget {
  final String serverUrl, userId;
  const FixedDepositScreen({super.key, required this.serverUrl, required this.userId});
  @override
  State<FixedDepositScreen> createState() => _FixedDepositScreenState();
}

class _FixedDepositScreenState extends State<FixedDepositScreen> {
  late final _Api _api = _Api(widget.serverUrl, widget.userId);
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false;

  @override
  void initState() { super.initState(); _load(); }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _load() async {
    try {
      final d = await _api.load();
      if (!mounted) return;
      setState(() {
        if (d['success'] == true) { _data = d; _error = null; }
        else { _error = '${d['message'] ?? 'Could not load your deposits.'}'; }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load your deposits. Check your connection.');
    }
  }

  Future<void> _new() async {
    final message = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => _NewDepositPage(api: _api, data: _data!)));
    await _load();
    if (message != null) _snack(message);
  }

  Future<void> _withdraw(Map<String, dynamic> d) async {
    if (_busy) return;
    final pin = await _askPin(context, 'Withdraw early?',
        'You will get back ${_naira(d['principal'] as num)}. You will lose the ${_naira(d['interest'] as num)} interest.');
    if (pin == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await _api.post('withdraw', {'id': d['id'], 'pin': pin});
      _snack(r['success'] == true
          ? '${_naira(d['principal'] as num)} is back in your wallet.'
          : '${r['message'] ?? 'Could not withdraw.'}');
    } catch (_) {
      _snack('Connection lost. Check the deposit below before trying again.');
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _setRenew(Map<String, dynamic> d, bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final r = await _api.post('auto-renew', {'id': d['id'], 'autoRenew': on});
      if (r['success'] != true) _snack('${r['message'] ?? 'Could not change auto-renew.'}');
    } catch (_) {
      _snack('Could not change auto-renew. Check your connection.');
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _rename(Map<String, dynamic> d) async {
    if (_busy) return;
    final name = await _askName(context, '${d['name'] ?? ''}');
    if (name == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await _api.post('rename', {'id': d['id'], 'name': name});
      if (r['success'] != true) _snack('${r['message'] ?? 'Could not change the name.'}');
    } catch (_) {
      _snack('Could not change the name. Check your connection.');
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(a, style: const TextStyle(color: _muted, fontSize: 13)),
          Text(b, style: const TextStyle(color: Colors.white, fontSize: 13)),
        ]),
      );

  Widget _deposit(Map<String, dynamic> d, bool allowEarly) {
    final status = '${d['status']}';
    final matured = DateTime.tryParse('${d['maturesAt']}')?.isBefore(DateTime.now()) ?? false;
    final open = status == 'active' || status == 'held';
    final label = switch (status) {
      'active' => matured ? 'Payout in progress' : 'Active',
      'held' => 'Payout pending',
      'paid' => 'Paid',
      'renewed' => 'Renewed',
      'withdrawn_early' => 'Withdrawn early',
      _ => status,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(_titled('${d['name'] ?? ''}'), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _gold, fontSize: 15, fontWeight: FontWeight.w600)),
          ),
          if (open)
            IconButton(
              tooltip: 'Rename',
              icon: const Icon(Icons.edit_outlined, color: _muted, size: 18),
              onPressed: _busy ? null : () => _rename(d),
            ),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(_naira(d['principal'] as num),
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          Text(label, style: TextStyle(color: open ? _gold : _muted, fontSize: 13)),
        ]),
        _row('Term', '${_days(d['days'] as num)} at ${_rate(d['annualRatePercent'] as num)} a year'),
        if (open) ...[
          _row('Interest', _naira(d['interest'] as num)),
          _row('You receive', _naira(d['maturityAmount'] as num)),
          _row('Matures', _date(d['maturesAt'])),
        ] else ...[
          _row('Paid to wallet', _naira(d['paidToWallet'] as num)),
          _row('Closed', _date(d['settledAt'])),
        ],
        if (status == 'active' && !matured) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            activeTrackColor: _green,
            value: d['autoRenew'] == true,
            onChanged: _busy ? null : (v) => _setRenew(d, v),
            title: const Text('Auto-renew', style: TextStyle(color: Colors.white, fontSize: 14)),
            subtitle: const Text('Interest goes to your wallet. The rest renews at the rate on that day.',
                style: TextStyle(color: _muted, fontSize: 12)),
          ),
          if (allowEarly)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy ? null : () => _withdraw(d),
                child: const Text('Withdraw early', style: TextStyle(color: _gold)),
              ),
            ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final deposits = ((data?['deposits'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final custodian = '${data?['custodianName'] ?? ''}';
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(backgroundColor: _card, foregroundColor: Colors.white, elevation: 0,
          title: const Text('Fixed Deposit', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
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
                  if (custodian.isNotEmpty)
                    Padding(padding: const EdgeInsets.only(bottom: 12),
                        child: Text('Deposits held by $custodian', style: const TextStyle(color: _muted, fontSize: 13))),
                  if (data['available'] == true)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black,
                            minimumSize: const Size.fromHeight(48)),
                        onPressed: _busy ? null : _new,
                        child: const Text('Open a Fixed Deposit', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  if (deposits.isEmpty)
                    const Padding(padding: EdgeInsets.only(top: 40),
                        child: Text('You have no deposits yet.', textAlign: TextAlign.center, style: TextStyle(color: _muted))),
                  for (final d in deposits) _deposit(d, data['allowEarlyWithdrawal'] == true),
                ]),
              ),
      ),
    );
  }
}

class _NewDepositPage extends StatefulWidget {
  final _Api api;
  final Map<String, dynamic> data;
  const _NewDepositPage({required this.api, required this.data});
  @override
  State<_NewDepositPage> createState() => _NewDepositPageState();
}

class _NewDepositPageState extends State<_NewDepositPage> {
  final _amountCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  late final List<Map<String, dynamic>> _products = ((widget.data['products'] as List?) ?? const [])
      .map((e) => Map<String, dynamic>.from(e as Map)).toList();
  int _pick = 0;
  bool _renew = false, _busy = false;
  String? _error;

  @override
  void dispose() { _nameCtrl.dispose(); _amountCtrl.dispose(); super.dispose(); }

  double get _amount => double.tryParse(_amountCtrl.text.replaceAll(',', '')) ?? 0;

  Future<void> _submit() async {
    final p = _products[_pick];
    final amount = _amount, days = p['days'] as num, rate = p['annualRatePercent'] as num;
    final min = p['minAmount'] as num, max = p['maxAmount'] as num;
    String? problem;
    if (amount < min || amount > max) { problem = 'Enter an amount between ${_naira(min)} and ${_naira(max)}.'; }
    else if (amount > ((widget.data['balance'] as num?) ?? 0)) { problem = 'Insufficient balance.'; }
    else if (widget.data['pinEnabled'] != true) { problem = 'Turn on your transaction PIN in Settings first.'; }
    setState(() => _error = problem);
    if (problem != null) return;

    final pin = await _askPin(context, 'Open Fixed Deposit',
        '${_naira(amount)} for ${_days(days)} at ${_rate(rate)} a year.');
    if (pin == null || !mounted) return;
    setState(() => _busy = true);
    final rnd = Random.secure();
    final body = {
      // The same reference is used for the retry, so the wallet can only be debited once.
      'reference': List.generate(32, (_) => rnd.nextInt(16).toRadixString(16)).join(),
      'name': _nameCtrl.text.trim(),
      'days': days, 'annualRatePercent': rate, 'amount': amount, 'autoRenew': _renew, 'pin': pin,
    };
    Map<String, dynamic>? r;
    for (var i = 0; i < 2 && r == null; i++) {
      try { r = await widget.api.post('create', body); } catch (_) {}
    }
    if (!mounted) return;
    if (r == null) {
      Navigator.pop(context, 'Connection lost. Check the list below before trying again.');
    } else if (r['success'] == true) {
      Navigator.pop(context, 'Your Fixed Deposit is open.');
    } else if (r['code'] == 'RATE_CHANGED') {
      Navigator.pop(context, '${r['message']}');
    } else {
      final message = '${r['message'] ?? 'Could not open the deposit.'}';
      setState(() { _busy = false; _error = message; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _products[_pick];
    final days = p['days'] as num, rate = p['annualRatePercent'] as num;
    final interest = (_amount * rate / 100 * days / 365 * 100).round() / 100;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(backgroundColor: _card, foregroundColor: Colors.white, elevation: 0,
          title: const Text('Open a Fixed Deposit', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Wallet balance: ${_naira((widget.data['balance'] as num?) ?? 0)}',
              style: const TextStyle(color: _muted, fontSize: 13)),
          const SizedBox(height: 16),
          const Text('What is it for? (optional)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in _nameIdeas.entries)
              ChoiceChip(
                selected: _nameCtrl.text == e.key,
                onSelected: _busy ? null : (on) => setState(() => _nameCtrl.text = on ? e.key : ''),
                backgroundColor: _card,
                selectedColor: _gold,
                showCheckmark: false,
                label: Text('${e.value} ${e.key}',
                    style: TextStyle(color: _nameCtrl.text == e.key ? Colors.black : Colors.white)),
              ),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: _nameCtrl,
            enabled: !_busy,
            maxLength: 30,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              filled: true,
              fillColor: _card,
              labelText: 'Or type your own name',
              labelStyle: TextStyle(color: _muted),
              counterStyle: TextStyle(color: _muted),
            ),
          ),
          const SizedBox(height: 16),
          const Text('How long?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < _products.length; i++)
              ChoiceChip(
                selected: i == _pick,
                onSelected: _busy ? null : (_) => setState(() { _pick = i; _error = null; }),
                backgroundColor: _card,
                selectedColor: _gold,
                showCheckmark: false,
                label: Text('${_days(_products[i]['days'] as num)} · ${_rate(_products[i]['annualRatePercent'] as num)}',
                    style: TextStyle(color: i == _pick ? Colors.black : Colors.white)),
              ),
          ]),
          const SizedBox(height: 16),
          TextField(
            controller: _amountCtrl,
            enabled: !_busy,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
            onChanged: (_) => setState(() => _error = null),
            style: const TextStyle(color: Colors.white, fontSize: 20),
            decoration: InputDecoration(
              filled: true,
              fillColor: _card,
              prefixText: '₦ ',
              prefixStyle: const TextStyle(color: Colors.white, fontSize: 20),
              labelText: 'Amount',
              labelStyle: const TextStyle(color: _muted),
              helperText: '${_naira(p['minAmount'] as num)} to ${_naira(p['maxAmount'] as num)}',
              helperStyle: const TextStyle(color: _muted),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Interest: ${_naira(interest)}', style: const TextStyle(color: _gold, fontSize: 15)),
              const SizedBox(height: 6),
              Text('You receive: ${_naira(_amount + interest)}',
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(widget.data['allowEarlyWithdrawal'] == true
                      ? 'If you withdraw early, you get your money back without the interest.'
                      : 'You cannot withdraw before the end date.',
                  style: const TextStyle(color: _muted, fontSize: 12)),
            ]),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: _green,
            value: _renew,
            onChanged: _busy ? null : (v) => setState(() => _renew = v),
            title: const Text('Auto-renew', style: TextStyle(color: Colors.white, fontSize: 14)),
            subtitle: const Text('Interest goes to your wallet. The rest renews at the rate on that day.',
                style: TextStyle(color: _muted, fontSize: 12)),
          ),
          if (_error != null)
            Padding(padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(_error!, style: const TextStyle(color: Color(0xFFFF8A80)))),
          const SizedBox(height: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black,
                minimumSize: const Size.fromHeight(48)),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                : const Text('Continue', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}
