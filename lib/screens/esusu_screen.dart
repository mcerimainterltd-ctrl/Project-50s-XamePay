// lib/screens/esusu_screen.dart
// XAMEPAY_ESUSU_UI_V1: Esusu entry button, group list, create, join and group pages.
// Limits and rules come from the server. The button stays hidden until the server makes it visible.
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../core/services/auth_service.dart';

const _bg = Color(0xFF04231B);
const _card = Color(0xFF0A3327);
const _muted = Color(0xFF8FB5A5);
const _gold = Color(0xFFE6C978);
const _green = Color(0xFF0FA66F);
const _red = Color(0xFFFF8A80);
const _every = {'daily': 'day', 'weekly': 'week', 'monthly': 'month'};
const _freqLabel = {'daily': 'Daily', 'weekly': 'Weekly', 'monthly': 'Monthly'};

typedef _Json = Map<String, dynamic>;

String _naira(num v) => '₦${NumberFormat('#,##0.00', 'en_US').format(v)}';
String _date(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}');
  return d == null ? '' : DateFormat('d MMM yyyy').format(d.toLocal());
}
num _n(dynamic v) => v is num ? v : 0;
List<_Json> _list(dynamic v) => ((v as List?) ?? const []).map((e) => _Json.from(e as Map)).toList();

// XAMEPAY_INVITE_UI_V1: finds the code in a pasted invite or link; returns '' when there is none.
String _inviteCode(String text) {
  final link = RegExp(r'/group/([A-Za-z2-9]{8})').firstMatch(text);
  if (link != null) return link.group(1)!.toUpperCase();
  final word = RegExp(r'(?:^|[^A-Za-z0-9])([A-HJ-NP-Z2-9]{8})(?![A-Za-z0-9])').firstMatch(text);
  return word?.group(1) ?? '';
}

class _Api {
  final String serverUrl, userId;
  const _Api(this.serverUrl, this.userId);

  Future<_Json> get([String path = '', Map<String, String> query = const {}]) async {
    final r = await http.get(
      Uri.parse('$serverUrl/api/wallet/esusu$path').replace(queryParameters: {'userId': userId, ...query}),
      headers: await AuthService().authenticatedHeaders(),
    ).timeout(const Duration(seconds: 15));
    return _Json.from(jsonDecode(r.body) as Map);
  }

  Future<_Json> post(String action, _Json body) async {
    final r = await http.post(
      Uri.parse('$serverUrl/api/wallet/esusu/$action'),
      headers: await AuthService().authenticatedHeaders(),
      body: jsonEncode({'userId': userId, ...body}),
    ).timeout(const Duration(seconds: 30));
    return _Json.from(jsonDecode(r.body) as Map);
  }

  // Safe to repeat: the server recognises a request it has already completed.
  Future<_Json?> postTwice(String action, _Json body) async {
    for (var i = 0; i < 2; i++) {
      try { return await post(action, body); } catch (_) {}
    }
    return null;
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

Future<bool> _confirm(BuildContext context, String title, String message, String action) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: _card,
      title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 17)),
      content: Text(message, style: const TextStyle(color: Colors.white70, fontSize: 14)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back', style: TextStyle(color: Colors.white54))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok == true;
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

Widget _button(String label, VoidCallback? onPressed, {bool busy = false}) => ElevatedButton(
      style: ElevatedButton.styleFrom(
          backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
          : Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    );

// XAMEPAY_ESUSU_TOGETHER_UI_V1
bool _together(_Json g) => g['kind'] == 'together';

// Payments that fit before the collection date if the group starts now. The server counts again at the start.
int _payments(String frequency, DateTime collect) {
  final now = DateTime.now(), last = collect.subtract(const Duration(days: 1));
  DateTime due(int n) {
    if (n == 0) return now; // XAMEPAY_ESUSU_CATCHUP_UI_V1: the first is taken at the start, the rest at 9:00 am
    if (frequency == 'daily') return DateTime(now.year, now.month, now.day + n, 9);
    if (frequency == 'weekly') return DateTime(now.year, now.month, now.day + 7 * n, 9);
    final end = DateTime(now.year, now.month + n + 1, 0).day;
    return DateTime(now.year, now.month + n, min(now.day, end), 9);
  }
  var n = 0;
  while (n < 400 && !due(n).isAfter(last)) { n++; }
  return n;
}

Widget _togetherRules(_Json g) {
  final every = _every['${g['frequency']}'] ?? 'time';
  final grace = _n(g['graceDays']).toInt(), periods = _n(g['periods']).toInt();
  final fee = _n(g['feePercent']), total = _n(g['pot']);
  final on = _date(g['collectAt']), keep = g['keepTrying'] == true;
  final rules = [
    'You save ${_naira(_n(g['contribution']))} every $every until $on.',
    'Everyone collects on the same day, $on. You receive your own savings${fee > 0 ? ', less a $fee% fee' : ''}.',
    if (periods > 0 && total > 0)
      '${g['startAt'] == null ? 'If it starts today, that is' : 'That is'} $periods payments, ${_naira(total)} in all${fee > 0 ? '. You would collect ${_naira(total * (100 - fee) / 100)}' : ''}.',
    'The first payment is taken when the organiser starts the group. The rest leave your wallet automatically${keep ? ' at 9:00 am on each due day' : ''}.',
    keep
        ? 'If a payment cannot be taken, we try every hour until it is paid, up to collection day. When you add money, every missed payment is taken. Anything still unpaid on collection day is skipped and you collect less.'
        : grace > 0
        ? 'If a payment cannot be taken, we keep trying for $grace ${grace == 1 ? 'day' : 'days'}. After that it is skipped and you collect less.'
        : 'If a payment cannot be taken, it is skipped and you collect less.',
    'You can leave at any time before collection day and get your savings back${fee > 0 ? ', less the same $fee% fee' : ''}.',
  ];
  return _box([
    _heading('How this group works'),
    for (final r in rules)
      Padding(padding: const EdgeInsets.only(bottom: 6),
          child: Text('•  $r', style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4))),
    const SizedBox(height: 4),
    const Text('Your savings are your own. If another member stops paying, you still collect yours in full. Savings do not earn interest.',
        style: TextStyle(color: _gold, fontSize: 13, height: 1.4)),
  ]);
}

// The rules a member agrees to before any money moves.
Widget _rules(_Json g) {
  if (_together(g)) return _togetherRules(g);
  final every = _every['${g['frequency']}'] ?? 'round';
  final grace = _n(g['graceDays']).toInt();
  final fee = _n(g['feePercent']);
  final rules = [
    'You pay ${_naira(_n(g['contribution']))} every $every, for ${g['size']} rounds.',
    'Each round, one member receives ${_naira(_n(g['pot']))}, including their own payment${fee > 0 ? ', less a $fee% fee' : ''}.',
    // XAMEPAY_ESUSU_TRUST_UI_V1
    switch (g['order']) {
      'random' => 'Turns are drawn at random when the group starts.',
      'chosen' => 'The organiser decides who receives first, and can change the turns until the group starts.',
      _ => 'Turns follow the order people join.',
    },
    if (_n(g['depositPerMember']) > 0)
      'You lock ${_naira(_n(g['depositPerMember']))} now as a security deposit. You get it back at the end if you pay every time.',
    'Payments leave your wallet automatically on each due date.',
    grace > 0
        ? 'If someone pays late, the payout can wait up to $grace ${grace == 1 ? 'day' : 'days'}. After that, their deposit is used.'
        : 'If someone does not pay on time, their deposit is used.',
    if (g['refillDeposit'] == true && _n(g['depositPerMember']) > 0)
      'If your deposit is used, it is refilled from your wallet automatically when you have enough money.',
    'If you owe a group, you cannot join or start another one until it is paid.',
  ];
  return _box([
    _heading('How this group works'),
    for (final r in rules)
      Padding(padding: const EdgeInsets.only(bottom: 6),
          child: Text('•  $r', style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4))),
    const SizedBox(height: 4),
    const Text('If a member stops paying for good, you may receive less. Only join people you trust.',
        style: TextStyle(color: _gold, fontSize: 13, height: 1.4)),
  ]);
}

// Button on the wallet card. Draws nothing unless the server says this user can see Esusu.
class EsusuEntry extends StatefulWidget { // XAMEPAY_CARD_ROW_V1: must sit directly in a Row
  final String serverUrl, userId, refreshKey;
  final ValueChanged<bool> onVisible;
  final Future<void> Function() onChanged;
  const EsusuEntry({super.key, required this.serverUrl, required this.userId,
      required this.refreshKey, required this.onChanged, required this.onVisible});
  @override
  State<EsusuEntry> createState() => _EsusuEntryState();
}

class _EsusuEntryState extends State<EsusuEntry> {
  bool _visible = false;

  @override
  void initState() { super.initState(); _check(); }

  @override
  void didUpdateWidget(EsusuEntry old) {
    super.didUpdateWidget(old);
    if (old.refreshKey != widget.refreshKey || old.userId != widget.userId) _check();
  }

  Future<void> _check() async {
    if (widget.userId.isEmpty) return;
    try {
      final d = await _Api(widget.serverUrl, widget.userId).get();
      if (mounted && d['success'] == true) {
        setState(() => _visible = d['visible'] == true);
        widget.onVisible(_visible);
      }
    } catch (_) {}
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => EsusuScreen(serverUrl: widget.serverUrl, userId: widget.userId)));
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
          child: const Text('🤝 Esusu', maxLines: 1,
              style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

class EsusuScreen extends StatefulWidget {
  final String serverUrl, userId;
  const EsusuScreen({super.key, required this.serverUrl, required this.userId});
  @override
  State<EsusuScreen> createState() => _EsusuScreenState();
}

class _EsusuScreenState extends State<EsusuScreen> {
  late final _Api _api = _Api(widget.serverUrl, widget.userId);
  _Json? _data;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final d = await _api.get();
      if (!mounted) return;
      setState(() {
        if (d['success'] == true) { _data = d; _error = null; }
        else { _error = '${d['message'] ?? 'Could not load your groups.'}'; }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load your groups. Check your connection.');
    }
  }

  Future<void> _go(Widget page) async {
    final message = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => page));
    await _load();
    if (message != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Widget _tile(_Json g) {
    final status = '${g['status']}';
    final rounds = _list(g['rounds']);
    final mine = rounds.where((r) => r['mine'] == true).toList();
    final together = _together(g);
    final label = switch (status) {
      'forming' => 'Waiting: ${g['joined']} of ${g['size']} joined',
      'active' when together => 'Saving: payment ${g['round']} of ${g['periods']}',
      'active' => 'Round ${g['round']} of ${g['size']}',
      'completed' => 'Finished',
      _ => 'Cancelled',
    };
    return GestureDetector(
      onTap: () => _go(_GroupPage(api: _api, group: g)),
      child: _box([
        Row(children: [
          Expanded(child: Text('🤝 ${g['name']}', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
          const Icon(Icons.chevron_right, color: _muted),
        ]),
        _line('Status', label, color: status == 'forming' || status == 'active' ? _gold : _muted),
        _line('You pay', '${_naira(_n(g['contribution']))} every ${_every['${g['frequency']}']}'),
        if (together && status != 'cancelled') ...[
          _line(status == 'completed' ? 'Collected' : 'Everyone collects', status == 'completed' ? _naira(_n(g['myPaidOut'])) : _date(g['collectAt'])),
          if (status == 'active') _line('You have saved', _naira(_n(g['mySaved'])), color: _green),
          if (_n(g['myLate']) > 0) _line('Payment not made', _naira(_n(g['myLate'])), color: _red),
        ],
        if (mine.isNotEmpty) _line('Your turn', 'Round ${mine.first['n']}, ${_date(mine.first['dueAt'])}'),
        if (_n(g['iOwe']) > 0) _line('You owe', _naira(_n(g['iOwe'])), color: _red),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final groups = _list(data?['groups']);
    final custodian = '${data?['custodianName'] ?? ''}';
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Contribution Groups (Esusu)'),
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
                        child: Text('Money held by $custodian', style: const TextStyle(color: _muted, fontSize: 13))),
                  if (data['available'] == true) ...[
                    _button('Start a group', () => _go(_CreatePage(api: _api, data: data))),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold),
                          minimumSize: const Size.fromHeight(48)),
                      onPressed: () => _go(_JoinPage(api: _api, pinEnabled: data['pinEnabled'] == true)),
                      child: const Text('Join with a code', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (groups.isEmpty)
                    const Padding(padding: EdgeInsets.only(top: 32),
                        child: Text('Save with people you know. Take turns to receive the full amount, or save together and all collect on the same day.',
                            textAlign: TextAlign.center, style: TextStyle(color: _muted, height: 1.5))),
                  for (final g in groups) _tile(g),
                ]),
              ),
      ),
    );
  }
}

class _CreatePage extends StatefulWidget {
  final _Api api;
  final _Json data;
  const _CreatePage({required this.api, required this.data});
  @override
  State<_CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<_CreatePage> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  int _size = 5;
  String _frequency = 'monthly', _order = 'joined', _kind = 'turns';
  DateTime? _collect; // collection day, 9:00
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _size = min(5, _maxMembers);
  }

  @override
  void dispose() { _name.dispose(); _amount.dispose(); super.dispose(); }

  bool get _newTerms => _n(widget.data['terms']) >= 2;
  bool get _canTogether => _n(widget.data['terms']) >= 3;
  bool get _keepTrying => _n(widget.data['terms']) >= 4;
  bool get _isTogether => _kind == 'together';
  int get _count => _collect == null ? 0 : _payments(_frequency, _collect!);

  void _setCollect(DateTime d) => setState(() { _collect = DateTime(d.year, d.month, d.day, 9); _error = null; });
  void _inMonths(int n) {
    final now = DateTime.now(), end = DateTime(now.year, now.month + n + 1, 0).day;
    _setCollect(DateTime(now.year, now.month + n, min(now.day, end)));
  }
  Future<void> _pickDate() async {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final first = today.add(const Duration(days: 2)), last = today.add(const Duration(days: 365));
    var initial = _collect ?? today.add(const Duration(days: 90));
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final d = await showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last,
        helpText: 'When does everyone collect?');
    if (d != null && mounted) _setCollect(d);
  }
  int get _maxMembers => max(2, _n(widget.data['maxMembers']).toInt());
  double get _value => double.tryParse(_amount.text) ?? 0;
  double get _deposit => _isTogether ? 0 : (_value * _n(widget.data['depositRounds']) * 100).round() / 100;

  Future<void> _submit() async {
    final low = _n(widget.data['minContribution']), high = _n(widget.data['maxContribution']);
    String? problem;
    if (_name.text.trim().isEmpty) { problem = 'Give the group a name.'; }
    else if (_value < low || _value > high) { problem = 'Each payment must be between ${_naira(low)} and ${_naira(high)}.'; }
    else if (_isTogether && _collect == null) { problem = 'Choose the day everyone collects.'; }
    else if (_isTogether && _count < 2) { problem = 'Choose a later collection day, so there are at least 2 payments.'; }
    else if (_deposit > _n(widget.data['balance'])) { problem = 'You need ${_naira(_deposit)} in your wallet for the security deposit.'; }
    else if (widget.data['pinEnabled'] != true) { problem = 'Turn on your transaction PIN in Settings first.'; }
    setState(() => _error = problem);
    if (problem != null) return;
    final pin = await _askPin(context, 'Start this group?',
        _isTogether
            ? 'No money leaves your wallet until you start the group. You accept the group rules.'
            : '${_naira(_deposit)} will be locked as your security deposit. You accept the group rules.');
    if (pin == null || !mounted) return;
    setState(() => _busy = true);
    final rnd = Random.secure();
    final r = await widget.api.postTwice('create', {
      'reference': List.generate(32, (_) => rnd.nextInt(16).toRadixString(16)).join(),
      'name': _name.text.trim(), 'contribution': _value, 'size': _size, 'frequency': _frequency,
      'order': _order, 'deposit': _deposit, 'pin': pin, if (_newTerms) 'terms': 2,
      if (_isTogether) ...{'kind': 'together', 'collectOn': DateFormat('yyyy-MM-dd', 'en_US').format(_collect!), 'terms': _keepTrying ? 4 : 3},
    });
    if (!mounted) return;
    if (r == null) {
      Navigator.pop(context, 'Connection lost. Check your groups before trying again.');
    } else if (r['success'] == true) {
      Navigator.pop(context, 'Group created. Open it to share the invite code.');
    } else {
      final message = '${r['message'] ?? 'Could not create the group.'}';
      setState(() { _busy = false; _error = message; });
    }
  }

  Widget _chip(String label, bool on, VoidCallback tap) => ChoiceChip(
        selected: on,
        onSelected: _busy ? null : (_) => tap(),
        backgroundColor: _card,
        selectedColor: _gold,
        showCheckmark: false,
        label: Text(label, style: TextStyle(color: on ? Colors.black : Colors.white)),
      );

  InputDecoration _field(String label, {String? prefix, String? helper}) => InputDecoration(
        filled: true,
        fillColor: _card,
        labelText: label,
        labelStyle: const TextStyle(color: _muted),
        prefixText: prefix,
        prefixStyle: const TextStyle(color: Colors.white, fontSize: 18),
        helperText: helper,
        helperStyle: const TextStyle(color: _muted),
        counterStyle: const TextStyle(color: _muted),
      );

  @override
  Widget build(BuildContext context) {
    final frequencies = ((widget.data['frequencies'] as List?) ?? const []).map((e) => '$e').toList();
    final grace = _n(widget.data['graceDays']);
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Start a group'),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (_canTogether) ...[
            _heading('How do members collect?'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _chip('Take turns', !_isTogether, () => setState(() { _kind = 'turns'; _error = null; })),
              _chip('Collect together', _isTogether, () => setState(() { _kind = 'together'; _error = null; })),
            ]),
            Padding(padding: const EdgeInsets.only(top: 8, bottom: 16),
                child: Text(_isTogether
                    ? 'Everyone saves, and everyone collects their own savings on the same day.'
                    : 'Each round, one member receives everyone\'s payments.',
                    style: const TextStyle(color: _muted, fontSize: 13, height: 1.4))),
          ],
          TextField(
            controller: _name,
            enabled: !_busy,
            maxLength: 30,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(color: Colors.white),
            decoration: _field('Group name'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _amount,
            enabled: !_busy,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
            onChanged: (_) => setState(() => _error = null),
            style: const TextStyle(color: Colors.white, fontSize: 18),
            decoration: _field('Each member pays', prefix: '₦ ',
                helper: '${_naira(_n(widget.data['minContribution']))} to ${_naira(_n(widget.data['maxContribution']))}'),
          ),
          const SizedBox(height: 16),
          _heading('How often?'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in frequencies)
              _chip(_freqLabel[f] ?? f, f == _frequency, () => setState(() => _frequency = f)),
          ]),
          const SizedBox(height: 16),
          if (_isTogether) ...[
            _heading('When does everyone collect?'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in const [1, 3, 6, 12])
                if (n > 1 || _frequency != 'monthly')
                  ActionChip(
                    backgroundColor: _card,
                    label: Text(n == 1 ? 'In 1 month' : 'In $n months', style: const TextStyle(color: Colors.white)),
                    onPressed: _busy ? null : () => _inMonths(n),
                  ),
            ]),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold),
                  minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : _pickDate,
              icon: const Icon(Icons.event, size: 20),
              label: Text(_collect == null ? 'Pick a date' : DateFormat('EEEE, d MMM yyyy').format(_collect!)),
            ),
            const SizedBox(height: 16),
          ],
          _heading(_isTogether ? 'How many people can join, including you?' : 'How many members, including you?'),
          Row(children: [
            IconButton(
              tooltip: 'Fewer members',
              onPressed: _busy || _size <= 2 ? null : () => setState(() => _size--),
              icon: const Icon(Icons.remove_circle_outline), color: _gold, disabledColor: Colors.white24,
            ),
            Text('$_size', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
            IconButton(
              tooltip: 'More members',
              onPressed: _busy || _size >= _maxMembers ? null : () => setState(() => _size++),
              icon: const Icon(Icons.add_circle_outline), color: _gold, disabledColor: Colors.white24,
            ),
          ]),
          const SizedBox(height: 16),
          if (!_isTogether) ...[
          _heading('Who receives first?'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _chip('Order of joining', _order == 'joined', () => setState(() => _order = 'joined')),
            _chip('Random draw', _order == 'random', () => setState(() => _order = 'random')),
            if (_newTerms) _chip('I will choose', _order == 'chosen', () => setState(() => _order = 'chosen')),
          ]),
          const SizedBox(height: 16),
          ],
          if (_isTogether && _collect != null)
            _rules({
              'kind': 'together', 'contribution': _value, 'frequency': _frequency, 'collectAt': _collect!.toIso8601String(),
              'periods': _count, 'pot': _value * _count, 'graceDays': _frequency == 'daily' ? min(1, grace) : grace,
              'feePercent': widget.data['togetherFeePercent'], 'keepTrying': _keepTrying,
            }),
          if (!_isTogether) _rules({
            'contribution': _value, 'size': _size, 'pot': _value * _size, 'frequency': _frequency, 'order': _order,
            'depositPerMember': _deposit, 'graceDays': _frequency == 'daily' ? min(1, grace) : grace,
            'feePercent': widget.data['feePercent'], 'refillDeposit': _newTerms,
          }),
          if (_error != null)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: _red))),
          _button('Create group', _submit, busy: _busy),
        ]),
      ),
    );
  }
}

class _JoinPage extends StatefulWidget {
  final _Api api;
  final bool pinEnabled;
  const _JoinPage({required this.api, required this.pinEnabled});
  @override
  State<_JoinPage> createState() => _JoinPageState();
}

class _JoinPageState extends State<_JoinPage> {
  final _code = TextEditingController();
  _Json? _group;
  bool _busy = false;
  String? _error;

  @override
  void dispose() { _code.dispose(); super.dispose(); }

  Future<void> _paste() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final code = _inviteCode(clip?.text ?? '');
    setState(() {
      _group = null;
      _error = code.isEmpty ? 'No invite code found. Copy the invite message or the code first.' : null;
      if (code.isNotEmpty) _code.text = code;
    });
    if (code.isNotEmpty) await _find();
  }

  Future<void> _find() async {
    if (_code.text.trim().length < 8) { setState(() => _error = 'Enter the 8-character code.'); return; }
    setState(() { _busy = true; _error = null; _group = null; });
    try {
      final d = await widget.api.get('/preview', {'code': _code.text.trim()});
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (d['success'] == true) { _group = _Json.from(d['group'] as Map); }
        else { _error = '${d['message'] ?? 'Could not find that group.'}'; }
      });
    } catch (_) {
      if (mounted) setState(() { _busy = false; _error = 'Could not check the code. Check your connection.'; });
    }
  }

  Future<void> _join() async {
    final g = _group!;
    if (g['isMember'] == true) { setState(() => _error = 'You are already in this group.'); return; }
    if (!widget.pinEnabled) { setState(() => _error = 'Turn on your transaction PIN in Settings first.'); return; }
    final pin = await _askPin(context, 'Join ${g['name']}?', _together(g)
        ? '${_naira(_n(g['contribution']))} will leave your wallet every ${_every['${g['frequency']}']} once the group starts, until ${_date(g['collectAt'])}. You accept the group rules.'
        : '${_naira(_n(g['depositPerMember']))} will be locked as your security deposit, and ${_naira(_n(g['contribution']))} will leave your wallet every ${_every['${g['frequency']}']}.');
    if (pin == null || !mounted) return;
    setState(() { _busy = true; _error = null; });
    final r = await widget.api.postTwice('join', {'code': _code.text.trim(), 'pin': pin, 'terms': _together(g) ? (g['keepTrying'] == true ? 4 : 3) : 2});
    if (!mounted) return;
    if (r == null) {
      Navigator.pop(context, 'Connection lost. Check your groups before trying again.');
    } else if (r['success'] == true) {
      Navigator.pop(context, 'You joined ${g['name']}.');
    } else {
      final message = '${r['message'] ?? 'Could not join the group.'}';
      setState(() { _busy = false; _error = message; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = _group;
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Join a group'),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(
            controller: _code,
            enabled: !_busy,
            maxLength: 8,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              TextInputFormatter.withFunction((before, after) {
                if (after.text.length <= 8) return after;
                final code = _inviteCode(after.text);
                return code.isEmpty ? after : TextEditingValue(text: code, selection: TextSelection.collapsed(offset: code.length));
              }),
            ],
            onChanged: (_) => setState(() { _group = null; _error = null; }),
            style: const TextStyle(color: Colors.white, fontSize: 20, letterSpacing: 4),
            decoration: const InputDecoration(
              filled: true,
              fillColor: _card,
              labelText: 'Invite code',
              labelStyle: TextStyle(color: _muted, letterSpacing: 0),
              counterStyle: TextStyle(color: _muted),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy ? null : _paste,
              icon: const Icon(Icons.content_paste, size: 18, color: _gold),
              label: const Text('Paste invite', style: TextStyle(color: _gold)),
            ),
          ),
          const SizedBox(height: 8),
          if (g != null) ...[
            _box([
              Text('🤝 ${g['name']}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
              _line('Organiser', '${g['organiser']}'),
              _line('Members', '${g['joined']} of ${g['size']} joined'),
              _line('You pay', '${_naira(_n(g['contribution']))} every ${_every['${g['frequency']}']}'),
              _together(g) ? _line('Everyone collects', _date(g['collectAt'])) : _line('Full amount each turn', _naira(_n(g['pot']))),
            ]),
            _rules(g),
          ],
          if (_error != null)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: _red))),
          _button(g == null ? 'Find group' : 'Accept rules and join', g == null ? _find : _join, busy: _busy),
        ]),
      ),
    );
  }
}

class _GroupPage extends StatefulWidget {
  final _Api api;
  final _Json group;
  const _GroupPage({required this.api, required this.group});
  @override
  State<_GroupPage> createState() => _GroupPageState();
}

class _GroupPageState extends State<_GroupPage> {
  late _Json _g = widget.group;
  bool _busy = false;

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _load() async {
    try {
      final d = await widget.api.get();
      final found = _list(d['groups']).where((g) => g['id'] == _g['id']).toList();
      if (mounted && found.isNotEmpty) setState(() => _g = found.first);
    } catch (_) {
      _snack('Could not refresh. Check your connection.');
    }
  }

  Future<void> _act(String action, String title, String message, String button, String done) async {
    if (_busy || !await _confirm(context, title, message, button) || !mounted) return;
    setState(() => _busy = true);
    _Json? r;
    try { r = await widget.api.post(action, {'id': _g['id']}); } catch (_) {}
    if (!mounted) return;
    if (r != null && r['success'] == true && action != 'start') { Navigator.pop(context, done); return; }
    _snack(r == null ? 'Connection lost. Refresh to see what happened.'
        : r['success'] == true ? done : '${r['message'] ?? 'Could not complete this.'}');
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  // Moves one member up a turn. The server refuses if the group changed in the meantime.
  Future<void> _moveUp(int turn) async {
    if (_busy) return;
    setState(() => _busy = true);
    final turns = [for (var i = 1; i <= _list(_g['members']).length; i++) i];
    turns[turn - 1] = turn - 1;
    turns[turn - 2] = turn;
    _Json? r;
    try { r = await widget.api.post('arrange', {'id': _g['id'], 'rev': _g['rev'], 'turns': turns}); } catch (_) {}
    if (!mounted) return;
    if (r != null && r['success'] == true) {
      final group = _Json.from(r['group'] as Map);
      setState(() { _g = group; _busy = false; });
      return;
    }
    _snack(r == null ? 'Connection lost. Please check the turns.' : '${r['message'] ?? 'Could not change the turns.'}');
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Widget _invite() {
    final code = '${_g['inviteCode']}';
    return _box([
      _heading('Invite code'),
      SelectableText(code, style: const TextStyle(color: _gold, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 4)),
      const SizedBox(height: 4),
      Text('${_g['joined']} of ${_g['size']} members have joined.', style: const TextStyle(color: _muted, fontSize: 13)),
      Row(children: [
        TextButton.icon(
          onPressed: () { Clipboard.setData(ClipboardData(text: code)); _snack('Code copied.'); },
          icon: const Icon(Icons.copy, size: 18, color: _gold),
          label: const Text('Copy', style: TextStyle(color: _gold)),
        ),
        TextButton.icon(
          onPressed: () => Share.share('Join my Esusu group "${_g['name']}" on XamePay. '
              'Each member ${_together(_g) ? 'saves' : 'pays'} ${_naira(_n(_g['contribution']))} every ${_every['${_g['frequency']}']}'
              '${_together(_g) ? ', and everyone collects on ${_date(_g['collectAt'])}' : ''}.\n\n'
              'Code: $code\n\n'
              'Tap here to copy the code:\n${widget.api.serverUrl}/group/$code\n\n'
              'Then open XamePay, tap Contribution Groups (Esusu), and choose Join with a code.'),
          icon: const Icon(Icons.share, size: 18, color: _gold),
          label: const Text('Share', style: TextStyle(color: _gold)),
        ),
      ]),
    ]);
  }

  Widget _round(_Json r) {
    final paid = r['status'] == 'paid';
    final due = !paid && (DateTime.tryParse('${r['dueAt']}')?.isBefore(DateTime.now()) ?? false);
    final unpaid = ((r['unpaid'] as List?) ?? const []).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${r['n']}. ${r['receiver']}${r['mine'] == true ? ' (you)' : ''}',
              style: TextStyle(color: r['mine'] == true ? _gold : Colors.white, fontSize: 14, fontWeight: FontWeight.w600))),
          Text(paid ? '✓ ${_naira(_n(r['paidOut']))}' : _date(r['dueAt']),
              style: TextStyle(color: paid ? _green : _muted, fontSize: 13)),
        ]),
        if (due)
          Text('Waiting for payments: ${r['paidCount']} of ${_g['size']} paid', style: const TextStyle(color: _gold, fontSize: 12)),
        if (unpaid.isNotEmpty) Text('Not paid: $unpaid', style: const TextStyle(color: _red, fontSize: 12)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = '${_g['status']}';
    final forming = status == 'forming', organiser = _g['isOrganiser'] == true;
    final full = _n(_g['joined']) >= _n(_g['size']);
    final members = _list(_g['members']), rounds = _list(_g['rounds']);
    final arrange = forming && organiser && _g['order'] == 'chosen';
    final together = _together(_g), active = status == 'active';
    final ready = together ? _n(_g['joined']) >= 2 : full;
    final fee = _n(_g['feePercent']), saved = _n(_g['mySaved']);
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('${_g['name']}'),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            if (_n(_g['iOwe']) > 0)
              _box([Text('You owe ${_naira(_n(_g['iOwe']))}. Add money to your wallet and it will be paid automatically.',
                  style: const TextStyle(color: _red, fontSize: 14, height: 1.4))]),
            if (forming) _invite(),
            _box([
              _line('Status', switch (status) {
                'forming' => 'Waiting for members',
                'active' when together => 'Saving: payment ${_g['round']} of ${_g['periods']}',
                'active' => 'Round ${_g['round']} of ${_g['size']}',
                'completed' => 'Finished',
                _ => 'Cancelled',
              }),
              _line('Each payment', '${_naira(_n(_g['contribution']))} every ${_every['${_g['frequency']}']}'),
              if (together) ...[
                _line('Everyone collects', _date(_g['collectAt'])),
                if (active && _g['nextDueAt'] != null) _line('Next payment', _date(_g['nextDueAt'])),
                if (active) _line('You have saved', _naira(saved), color: _green),
                if (_n(_g['myLate']) > 0) _line('Payment not made', _naira(_n(_g['myLate'])), color: _red),
                if (_n(_g['myMissed']) > 0) _line('Payments skipped', '${_g['myMissed']}', color: _red),
                if (status == 'completed') ...[
                  _line('You collected', _naira(_n(_g['myPaidOut'])), color: _green),
                  if (_n(_g['myFee']) > 0) _line('Fee', _naira(_n(_g['myFee']))),
                ],
              ] else ...[
                _line('Full amount each turn', _naira(_n(_g['pot']))),
                _line('Your security deposit', _naira(_n(_g['myDeposit']))),
              ],
              _line('Organiser', '${_g['organiser']}'),
            ]),
            if (together)
              _box([
                _heading('Members (${members.length})'),
                for (final m in members)
                  Padding(padding: const EdgeInsets.only(bottom: 6),
                      child: Text('•  ${m['name']}${m['me'] == true ? ' (you)' : ''}', style: const TextStyle(color: Colors.white, fontSize: 14))),
              ])
            else if (rounds.isEmpty)
              _box([
                _heading(_g['order'] == 'random' ? 'Members' : 'Members, in turn order'),
                if (arrange)
                  const Padding(padding: EdgeInsets.only(bottom: 6),
                      child: Text('Tap an arrow to move someone up. Put the people you trust most first.',
                          style: TextStyle(color: _muted, fontSize: 13))),
                for (final m in members)
                  Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(children: [
                    Expanded(child: Text('${_g['order'] == 'random' ? '•' : '${m['turn']}.'} ${m['name']}${m['me'] == true ? ' (you)' : ''}',
                        style: const TextStyle(color: Colors.white, fontSize: 14))),
                    if (arrange && _n(m['turn']) > 1)
                      IconButton(
                        tooltip: 'Move ${m['name']} up',
                        onPressed: _busy ? null : () => _moveUp(_n(m['turn']).toInt()),
                        icon: const Icon(Icons.arrow_upward, size: 20), color: _gold, disabledColor: Colors.white24,
                      ),
                  ])),
              ])
            else
              _box([_heading('Turns'), for (final r in rounds) _round(r)]),
            _rules(_g),
            if (forming && organiser) ...[
              _button(ready ? 'Start the group' : together ? 'Waiting for 1 more person to join' : 'Waiting for everyone to join',
                  ready ? () => _act('start', 'Start now?', together
                      ? 'The first payment of ${_naira(_n(_g['contribution']))} leaves every member\'s wallet now. Nobody else can join after this.'
                      : 'The first payment of ${_naira(_n(_g['contribution']))} leaves every member\'s wallet now, and the first turn is paid. This cannot be undone.',
                      'Start', 'The group has started.') : null, busy: _busy),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : () => _act('cancel', 'Cancel this group?',
                    together ? 'Nobody has paid yet, so no money moves.' : 'Every member gets their security deposit back.',
                    'Cancel group', together ? 'Group cancelled.' : 'Group cancelled. Deposits returned.'),
                child: const Text('Cancel group', style: TextStyle(color: _red)),
              ),
            ],
            if (forming && !organiser)
              TextButton(
                onPressed: _busy ? null : () => _act('leave', 'Leave this group?',
                    together ? 'You have not paid anything yet.' : 'Your security deposit goes back to your wallet.',
                    'Leave', together ? 'You left the group.' : 'You left the group. Your deposit is back in your wallet.'),
                child: const Text('Leave group', style: TextStyle(color: _red)),
              ),
            if (together && active)
              TextButton(
                onPressed: _busy ? null : () => _act('leave', 'Leave and take your savings?',
                    'You have saved ${_naira(saved)}. You receive ${_naira(saved * (100 - fee) / 100)} now${fee > 0 ? ', after the $fee% fee' : ''}. You cannot rejoin.',
                    'Leave group', 'You left the group. Your savings are in your wallet.'),
                child: const Text('Leave and take my savings', style: TextStyle(color: _red)),
              ),
          ]),
        ),
      ),
    );
  }
}
