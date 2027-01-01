// lib/screens/schedules_screen.dart
// XAMEPAY_SCHEDULES_UI_V1: scheduled payments. Pay one or many people on chosen dates, a fixed amount or a percentage of the wallet.
// The server works out every amount, checks every name and makes every payment. The button stays hidden until the server makes it visible.
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../core/services/auth_service.dart';
import 'pin_help.dart';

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
// Dates travel as plain days, such as 2027-01-28, so the phone's own time zone can never move them.
String _day(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String _nice(dynamic day) { final d = DateTime.tryParse(_s(day)); return d == null ? '' : DateFormat('EEE d MMM yyyy').format(d); }
String _often(String c) => c == 'daily' ? 'Every day' : c == 'weekly' ? 'Every week' : c == 'monthly' ? 'Every month' : 'Once';
String _people(int n) => n == 1 ? '1 person' : '$n people';
String _share(_Json p) => p['type'] == 'percent'
    ? '${_plain(_n(p['value']))}%${_n(p['max']) > 0 ? ', up to ${_naira(_n(p['max']))}' : ''}'
    : _naira(_n(p['value']));
String _where(_Json p) => p['kind'] == 'bank' ? '${_s(p['bankName'])} · ${_s(p['to'])}' : 'XamePay · ${_s(p['to'])}';

class _Api {
  final String serverUrl, userId;
  const _Api(this.serverUrl, this.userId);
  Future<_Json> load() async {
    final r = await http.get(
      Uri.parse('$serverUrl/api/wallet/schedules').replace(queryParameters: {'userId': userId}),
      headers: await AuthService().authenticatedHeaders(),
    ).timeout(const Duration(seconds: 20));
    return _map(jsonDecode(r.body));
  }
  // Always gives an answer that can be shown, also when the connection is lost
  Future<_Json> post(String action, _Json body) async {
    try {
      final r = await http.post(
        Uri.parse('$serverUrl/api/wallet/schedules/$action'),
        headers: await AuthService().authenticatedHeaders(),
        body: jsonEncode({'userId': userId, ...body}),
      ).timeout(const Duration(seconds: 90));
      final d = _map(jsonDecode(r.body));
      return d.isEmpty ? {'message': 'That did not work. Please try again.'} : d;
    } catch (_) {
      return {'message': 'Connection lost. Please try again.'};
    }
  }
  Future<List<_Json>> banks() async {
    final r = await http.get(Uri.parse('$serverUrl/api/wallet/banklist?cc=NG'), headers: await AuthService().authenticatedHeaders()).timeout(const Duration(seconds: 15));
    final l = _list(_map(jsonDecode(r.body))['banks']);
    l.sort((a, b) => _s(a['name']).toLowerCase().compareTo(_s(b['name']).toLowerCase()));
    return l;
  }
  Future<List<_Json>> saved() async {
    try {
      final r = await http.get(Uri.parse('$serverUrl/api/wallet/beneficiaries/$userId'), headers: await AuthService().authenticatedHeaders()).timeout(const Duration(seconds: 10));
      return _list(_map(jsonDecode(r.body))['beneficiaries']);
    } catch (_) { return <_Json>[]; }
  }
}

Future<String?> _askPin(BuildContext context, _Api api, String title, String message) {
  var pin = '';
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: _card,
      title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 17)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(message, style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4)),
        const SizedBox(height: 12),
        TextField(
          autofocus: true, obscureText: true, maxLength: 6,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (v) => pin = v,
          style: const TextStyle(color: Colors.white, fontSize: 20, letterSpacing: 8),
          decoration: const InputDecoration(filled: false, counterText: '', labelText: 'Transaction PIN', labelStyle: TextStyle(color: _muted, letterSpacing: 0, fontSize: 14)),
        ),
      ]),
      actions: [
        TextButton(onPressed: () { Navigator.pop(ctx); showPinHelp(context, api.serverUrl, api.userId, forgot: true); }, child: const Text('Forgot PIN?', style: TextStyle(color: _gold))),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size(88, 40)),
          onPressed: () { if (pin.length >= 4) Navigator.pop(ctx, pin); },
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
}

Future<bool> _sure(BuildContext context, String title, String message, String yes) async => await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 17)),
        content: Text(message, style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Go back', style: TextStyle(color: Colors.white54))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes, style: const TextStyle(color: _gold, fontWeight: FontWeight.w700))),
        ],
      ),
    ) ?? false;

AppBar _bar(String t) => AppBar(backgroundColor: _card, foregroundColor: Colors.white, elevation: 0,
    title: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)));
Widget _box(List<Widget> c) => Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: c));
Widget _head(String t) => Padding(padding: const EdgeInsets.only(bottom: 8),
    child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)));
Widget _note(String t, {Color color = _muted}) => Padding(padding: const EdgeInsets.only(top: 6),
    child: Text(t, style: TextStyle(color: color, fontSize: 12.5, height: 1.4)));
Widget _line(String a, String b, {Color color = Colors.white, bool bold = false}) => Padding(padding: const EdgeInsets.only(top: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(a, style: const TextStyle(color: _muted, fontSize: 13)),
      const SizedBox(width: 12),
      Expanded(child: Text(b, textAlign: TextAlign.right, style: TextStyle(color: color, fontSize: bold ? 15 : 13, fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
    ]));
InputDecoration _dec(String label, {String? prefix, String? suffix}) => InputDecoration(filled: true, fillColor: _bg, labelText: label, counterText: '',
    labelStyle: const TextStyle(color: _muted), prefixText: prefix, suffixText: suffix,
    prefixStyle: const TextStyle(color: Colors.white, fontSize: 16), suffixStyle: const TextStyle(color: Colors.white, fontSize: 16));
final _money = [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))];
const _number = TextInputType.numberWithOptions(decimal: true);
Widget _chips(String value, List<List<String>> options, void Function(String)? onPick) => Wrap(spacing: 8, runSpacing: 4, children: [
      for (final o in options)
        ChoiceChip(label: Text(o[1]), selected: value == o[0], selectedColor: _gold, backgroundColor: _bg,
            labelStyle: TextStyle(color: value == o[0] ? Colors.black : Colors.white, fontSize: 13),
            onSelected: onPick == null ? null : (_) => onPick(o[0])),
    ]);
Widget _mainButton(String text, bool busy, VoidCallback? onTap) => ElevatedButton(
      style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
      onPressed: busy ? null : onTap,
      child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
          : Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
Widget _problem(String? t) => t == null || t.isEmpty ? const SizedBox.shrink()
    : Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t, style: const TextStyle(color: _red, height: 1.4)));

// Full-width button on the wallet card. Draws nothing unless the server says this user can see the section.
class SchedulesEntry extends StatefulWidget {
  final String serverUrl, userId, refreshKey;
  final List<Map<String, String>> contacts;
  final ValueChanged<bool> onVisible; // XAME_LINK_UI_V1: shares its line with My Xame Link
  const SchedulesEntry({super.key, required this.serverUrl, required this.userId, required this.refreshKey, required this.contacts, required this.onVisible});
  @override
  State<SchedulesEntry> createState() => _SchedulesEntryState();
}

class _SchedulesEntryState extends State<SchedulesEntry> {
  bool _visible = false;
  @override
  void initState() { super.initState(); _check(); }
  @override
  void didUpdateWidget(SchedulesEntry old) { super.didUpdateWidget(old); if (old.refreshKey != widget.refreshKey || old.userId != widget.userId) _check(); }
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
    return Expanded(child: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SchedulesScreen(serverUrl: widget.serverUrl, userId: widget.userId, contacts: widget.contacts))),
        child: Container(
          width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0x80E6C978))),
          child: const Text('📅 Schedules', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ),
      ),
    ));
  }
}

class SchedulesScreen extends StatefulWidget {
  final String serverUrl, userId;
  final List<Map<String, String>> contacts;
  const SchedulesScreen({super.key, required this.serverUrl, required this.userId, required this.contacts});
  @override
  State<SchedulesScreen> createState() => _SchedulesScreenState();
}

class _SchedulesScreenState extends State<SchedulesScreen> {
  late final _Api _api = _Api(widget.serverUrl, widget.userId);
  _Json? _data;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final d = await _api.load();
      if (!mounted) return;
      setState(() { if (d['success'] == true) { _data = d; _error = null; } else { _error = d['message'] == null ? 'Could not load your schedules.' : _s(d['message']); } });
    } catch (_) { if (mounted) setState(() => _error = 'Could not load your schedules. Check your connection.'); }
  }

  void _say(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _openNew() async {
    if (_data!['pinOn'] != true) { _say('Turn on your transaction PIN in Settings first. It protects scheduled payments.'); return; }
    final r = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => _Editor(api: _api, data: _data!, contacts: widget.contacts)));
    if (!mounted) return;
    if (r != null) _say(r);
    await _load();
  }

  Future<void> _open(_Json d) async {
    final r = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => _Detail(api: _api, data: _data!, item: d, contacts: widget.contacts)));
    if (!mounted) return;
    if (r != null) _say(r);
    await _load();
  }

  Widget _tile(_Json d) {
    final paused = d['status'] == 'paused';
    return GestureDetector(
      onTap: () => _open(d),
      child: _box([
        Row(children: [
          Expanded(child: Text(_s(d['name']), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
          const Icon(Icons.chevron_right, color: Colors.white38),
        ]),
        const SizedBox(height: 4),
        Text('${_people(_list(d['people']).length)} · ${_often(_s(d['cadence'])).toLowerCase()}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
        const SizedBox(height: 2),
        Text(paused ? 'Paused' : 'Next: ${_nice(d['nextDate'])}', style: TextStyle(color: paused ? _red : _gold, fontSize: 13, fontWeight: FontWeight.w600)),
        if (d['waiting'] == true) _note('Waiting for money. Add money today and we will pay it. We try every hour until midnight.', color: _red),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data, items = _list(data?['schedules']), runs = _list(data?['runs']);
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Scheduled payments'),
      floatingActionButton: data == null ? null : FloatingActionButton.extended(
        backgroundColor: _gold, foregroundColor: Colors.black, onPressed: _openNew, icon: const Icon(Icons.add), label: const Text('New schedule')),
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
                      child: Text('XamePay pays the people you choose, on the dates you choose, at ${_s(data['time'])} Nigerian time.', style: const TextStyle(color: _gold, fontSize: 13, height: 1.4))),
                  if (data['pinOn'] != true) _box([const Text('Turn on your transaction PIN in Settings first. It protects scheduled payments.', style: TextStyle(color: _red, fontSize: 13, height: 1.4))]),
                  if (items.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 32),
                      child: Text('Nothing scheduled yet. Tap “New schedule” to pay salaries, rent or family without having to remember.', textAlign: TextAlign.center, style: TextStyle(color: _muted, height: 1.5))),
                  for (final d in items) _tile(d),
                  if (runs.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _head('Past payments'),
                    for (final r in runs) _RunBox(run: r),
                  ],
                ]),
              ),
      ),
    );
  }
}

class _RunBox extends StatelessWidget {
  final _Json run;
  const _RunBox({required this.run});
  static const _states = {'paid': 'Paid', 'processing': 'On its way', 'refunded': 'Failed, money returned', 'notpaid': 'Not paid'};
  @override
  Widget build(BuildContext context) {
    final items = _list(run['items']), status = _s(run['status']), none = items.every((i) => i['state'] == 'notpaid');
    final word = status == 'missed' ? 'Missed' : status == 'skipped' ? 'Skipped' : none ? 'Nobody paid' : _naira(_n(run['total']));
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          iconColor: _gold, collapsedIconColor: Colors.white38,
          title: Text(_s(run['name']), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text('${_nice(run['date'])} · $word', style: TextStyle(color: status == 'missed' ? _red : _muted, fontSize: 12.5)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_s(run['note']).isNotEmpty) _note(_s(run['note'])),
            if (run['reduced'] == true) _note('The percentages were reduced so they fit your balance.'),
            for (final i in items) Padding(padding: const EdgeInsets.only(top: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_s(i['name']), style: const TextStyle(color: Colors.white, fontSize: 13)),
                Text(_states[i['state']] ?? 'On its way', style: TextStyle(fontSize: 12, color: i['state'] == 'paid' ? _green : i['state'] == 'processing' ? _gold : _red)),
                if (i['state'] == 'notpaid' && _s(i['note']).isNotEmpty) Text(_s(i['note']), style: const TextStyle(color: _muted, fontSize: 12)),
              ])),
              if (_n(i['amount']) > 0) Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(_naira(_n(i['amount'])), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                Text('fee ${_naira(_n(i['fee']))}', style: const TextStyle(color: _muted, fontSize: 11)),
              ]),
            ])),
          ],
        ),
      ),
    );
  }
}

class _Detail extends StatefulWidget {
  final _Api api; final _Json data, item; final List<Map<String, String>> contacts;
  const _Detail({required this.api, required this.data, required this.item, required this.contacts});
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  late _Json _d = widget.item;
  bool _busy = false;
  String? _error;

  Future<void> _do(String action, String done, {String? pin, bool close = false}) async {
    setState(() { _busy = true; _error = null; });
    final r = await widget.api.post(action, {'id': _d['id'], if (pin != null) 'pin': pin});
    if (!mounted) return;
    setState(() { _busy = false; if (r['success'] == true) { _d = _map(r['schedule']); } else { _error = _s(r['message']); } });
    if (r['success'] != true) return;
    if (close) { Navigator.of(context).pop(done); return; }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
  }

  Future<void> _edit() async {
    final r = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => _Editor(api: widget.api, data: widget.data, contacts: widget.contacts, item: _d)));
    if (r != null && mounted) Navigator.of(context).pop(r);
  }

  Widget _button(IconData icon, String text, VoidCallback onTap, {Color color = _gold}) => Padding(padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: color, side: BorderSide(color: color), minimumSize: const Size.fromHeight(46)),
        onPressed: _busy ? null : onTap, icon: Icon(icon, size: 18), label: Text(text)));

  @override
  Widget build(BuildContext context) {
    final people = _list(_d['people']), paused = _d['status'] == 'paused', once = _d['cadence'] == 'once';
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar(_s(_d['name'])),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        _box([
          _line('How often', _often(_s(_d['cadence']))),
          _line(paused ? 'Status' : 'Next payment', paused ? 'Paused' : '${_nice(_d['nextDate'])}, ${_s(widget.data['time'])}', color: paused ? _red : _gold),
          if (_s(_d['endDate']).isNotEmpty) _line('Ends', _nice(_d['endDate'])),
          if (_n(_d['keep']) > 0) _line('Always keep in wallet', _naira(_n(_d['keep']))),
          if (_d['waiting'] == true) _note('Waiting for money. Add money today and we will pay it. We try every hour until midnight.', color: _red),
        ]),
        _box([
          _head(_people(people.length)),
          for (final p in people) _Person(p: p, right: _share(p)),
        ]),
        _problem(_error),
        _button(Icons.edit_outlined, 'Edit', _edit),
        if (!paused && !once) _button(Icons.skip_next_outlined, 'Skip the next payment', () async {
          if (await _sure(context, 'Skip this payment?', 'Nobody will be paid on ${_nice(_d['nextDate'])}. The schedule carries on after that.', 'Skip it') && mounted) await _do('skip', 'Skipped.');
        }),
        if (!paused) _button(Icons.pause, 'Pause', () => _do('pause', 'Paused. Nobody will be paid until you start it again.')),
        if (paused) _button(Icons.play_arrow, 'Start again', () async {
          final pin = await _askPin(context, widget.api, 'Start again?', 'Payments will go out by themselves again.');
          if (pin != null && mounted) await _do('resume', 'Started again.', pin: pin);
        }),
        _button(Icons.close, 'Cancel this schedule', () async {
          if (await _sure(context, 'Cancel this schedule?', 'No more payments will be made from it. Payments already made are not affected.', 'Cancel it') && mounted) await _do('cancel', 'Schedule cancelled.', close: true);
        }, color: _red),
      ])),
    );
  }
}

class _Person extends StatelessWidget {
  final _Json p; final String right; final String? under; final VoidCallback? onTap, onRemove;
  const _Person({required this.p, required this.right, this.under, this.onTap, this.onRemove});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_s(p['name']), style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
            Text('${_s(p['label']).isEmpty ? '' : '${_s(p['label'])} · '}${_where(p)}', style: const TextStyle(color: _muted, fontSize: 12)),
          ])),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(right, style: const TextStyle(color: _gold, fontSize: 14, fontWeight: FontWeight.w600)),
            if (under != null) Text(under!, style: const TextStyle(color: _muted, fontSize: 11)),
          ]),
          if (onRemove != null) IconButton(onPressed: onRemove, icon: const Icon(Icons.close, size: 18, color: Colors.white54), tooltip: 'Remove', padding: const EdgeInsets.only(left: 8), constraints: const BoxConstraints()),
        ])),
      );
}

// Creates a schedule, or edits one when `item` is given.
class _Editor extends StatefulWidget {
  final _Api api; final _Json data; final _Json? item; final List<Map<String, String>> contacts;
  const _Editor({required this.api, required this.data, required this.contacts, this.item});
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  // The app locks itself after 30 seconds away, for example while the user looks up an account number. What was typed is kept until XamePay is closed.
  static _Json? _draft;
  final _name = TextEditingController(), _keep = TextEditingController();
  List<_Json> _who = [];
  String _cadence = 'monthly';
  DateTime? _start, _end;
  String _ref = '';
  bool _busy = false, _done = false, _fromDraft = false;
  String? _error;

  DateTime get _tomorrow => DateTime.tryParse(_s(widget.data['tomorrow'])) ?? DateTime.now().add(const Duration(days: 1));

  @override
  void initState() {
    super.initState();
    final d = widget.item, kept = d == null && _draft != null && _draft!['userId'] == widget.api.userId ? _draft : null, from = d ?? kept;
    _fromDraft = kept != null;
    if (from != null) {
      _name.text = _s(from['name']);
      if (_n(from['keep']) > 0) _keep.text = _plain(_n(from['keep']));
      _who = _list(from['people']);
      _cadence = _s(from['cadence']);
      _start = DateTime.tryParse(_s(from['nextDate']));
      _end = DateTime.tryParse(_s(from['endDate']));
      if (_start != null && _start!.isBefore(_tomorrow)) _start = null;
    }
    _ref = kept == null ? _newRef() : _s(kept['ref']);
  }

  // The same reference goes with every try, so a lost connection can never save the schedule twice
  static String _newRef() { final r = Random.secure(); return 'app-${List.generate(20, (_) => r.nextInt(16).toRadixString(16)).join()}'; }

  @override
  void dispose() {
    if (widget.item == null) {
      _draft = _done || (_who.isEmpty && _name.text.trim().isEmpty) ? null : {'userId': widget.api.userId, 'ref': _ref, 'name': _name.text, 'keep': double.tryParse(_keep.text) ?? 0,
        'people': _who, 'cadence': _cadence, 'nextDate': _start == null ? '' : _day(_start!), 'endDate': _end == null ? '' : _day(_end!)};
    }
    _name.dispose(); _keep.dispose(); super.dispose();
  }

  void _startOver() => setState(() { _name.clear(); _keep.clear(); _who = []; _cadence = 'monthly'; _start = null; _end = null; _ref = _newRef(); _fromDraft = false; _error = null; });

  Future<void> _person([int? i]) async {
    final max = _n(widget.data['maxPeople']).toInt();
    if (i == null && _who.length >= max) { setState(() => _error = 'A schedule can pay up to $max people.'); return; }
    final p = await Navigator.of(context).push<_Json>(MaterialPageRoute(builder: (_) => _PersonPage(api: widget.api, data: widget.data, contacts: widget.contacts, item: i == null ? null : _who[i])));
    if (p == null || !mounted) return;
    setState(() { _error = null; if (i == null) { _who.add(p); } else { _who[i] = p; } });
  }

  Future<DateTime?> _pick(DateTime? now, DateTime first, String help) {
    final last = DateTime(_tomorrow.year + 2, _tomorrow.month, _tomorrow.day);
    final at = now == null || now.isBefore(first) ? first : now.isAfter(last) ? last : now;
    return showDatePicker(context: context, firstDate: first, lastDate: last, initialDate: at, helpText: help);
  }

  Future<void> _review() async {
    FocusScope.of(context).unfocus();
    var percent = 0.0;
    for (final p in _who) { if (p['type'] == 'percent') percent += _n(p['value']); }
    String? problem;
    if (_who.isEmpty) { problem = 'Add at least one person.'; }
    else if (percent > 100.0001) { problem = 'The percentages add up to ${_plain(percent)}%. They cannot be more than 100%.'; }
    else if (_start == null) { problem = 'Choose the first payment date.'; }
    else if (_cadence != 'once' && _end != null && _end!.isBefore(_start!)) { problem = 'The end date must not be before the first payment.'; }
    setState(() => _error = problem);
    if (problem != null) return;
    final body = <String, dynamic>{'name': _name.text.trim(), 'people': _who, 'cadence': _cadence, 'startDate': _day(_start!), 'endDate': _cadence == 'once' || _end == null ? '' : _day(_end!), 'keep': double.tryParse(_keep.text) ?? 0};
    setState(() => _busy = true);
    final r = await widget.api.post('preview', body);
    if (!mounted) return;
    setState(() { _busy = false; if (r['success'] != true) _error = _s(r['message']); });
    if (r['success'] != true) return;
    final saved = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => _Review(api: widget.api, data: widget.data, body: body, answer: r, editId: widget.item == null ? null : _s(widget.item!['id']), clientRef: _ref)));
    if (saved != null && mounted) { _done = true; Navigator.of(context).pop(saved); }
  }

  Widget _dateButton(String empty, String prefix, DateTime? d, Future<void> Function() onTap) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold), minimumSize: const Size.fromHeight(46)),
        icon: const Icon(Icons.calendar_today, size: 16), onPressed: _busy ? null : onTap, label: Text(d == null ? empty : '$prefix${_nice(_day(d))}'));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar(widget.item == null ? 'New schedule' : 'Edit schedule'),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        if (_fromDraft) _box([
          const Text('We kept what you typed earlier.', style: TextStyle(color: Colors.white70, fontSize: 13)),
          TextButton(style: TextButton.styleFrom(padding: EdgeInsets.zero), onPressed: _busy ? null : _startOver, child: const Text('Start with an empty form', style: TextStyle(color: _gold))),
        ]),
        _box([
          TextField(controller: _name, enabled: !_busy, maxLength: 40, style: const TextStyle(color: Colors.white), decoration: _dec('Name (e.g. Salaries, Family)')),
        ]),
        _box([
          _head('Who gets paid?'),
          for (var i = 0; i < _who.length; i++) _Person(p: _who[i], right: _share(_who[i]), onTap: _busy ? null : () => _person(i), onRemove: _busy ? null : () => setState(() => _who.removeAt(i))),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold), minimumSize: const Size.fromHeight(46)),
            onPressed: _busy ? null : () => _person(), icon: const Icon(Icons.person_add_alt, size: 18), label: Text(_who.isEmpty ? 'Add a person' : 'Add another person')),
          if (_who.isNotEmpty) _note('Tap a person to change the amount.'),
        ]),
        _box([
          _head('When?'),
          _chips(_cadence, const [['once', 'Once'], ['daily', 'Every day'], ['weekly', 'Every week'], ['monthly', 'Every month']], _busy ? null : (v) => setState(() => _cadence = v)),
          const SizedBox(height: 10),
          _dateButton('Choose the date', _cadence == 'once' ? 'On ' : 'First: ', _start, () async {
            final d = await _pick(_start, _tomorrow, _cadence == 'once' ? 'When should we pay?' : 'First payment');
            if (d != null && mounted) setState(() => _start = d);
          }),
          if (_cadence == 'monthly' && _start != null && _start!.day > 28) _note('In shorter months we pay on the last day of the month.'),
          if (_cadence != 'once') ...[
            const SizedBox(height: 8),
            _dateButton('End date (optional)', 'Ends ', _end, () async {
              final d = await _pick(_end, _start ?? _tomorrow, 'Last possible payment');
              if (d != null && mounted) setState(() => _end = d);
            }),
            if (_end != null) TextButton(onPressed: _busy ? null : () => setState(() => _end = null), child: const Text('Remove the end date', style: TextStyle(color: Colors.white70))),
          ],
          _note('Payments go out at ${_s(widget.data['time'])} Nigerian time.'),
        ]),
        _box([
          _head('Always keep in my wallet (optional)'),
          TextField(controller: _keep, enabled: !_busy, keyboardType: _number, inputFormatters: _money, style: const TextStyle(color: Colors.white, fontSize: 16), decoration: _dec('Amount to keep', prefix: '₦ ')),
          _note('This schedule never takes your wallet below this amount.'),
        ]),
        _problem(_error),
        _mainButton('Review', _busy, _review),
      ])),
    );
  }
}

class _PersonPage extends StatefulWidget {
  final _Api api; final _Json data; final _Json? item; final List<Map<String, String>> contacts;
  const _PersonPage({required this.api, required this.data, required this.contacts, this.item});
  @override
  State<_PersonPage> createState() => _PersonPageState();
}

class _PersonPageState extends State<_PersonPage> {
  final _to = TextEditingController(), _value = TextEditingController(), _max = TextEditingController(), _label = TextEditingController();
  String _kind = 'xame', _type = 'fixed', _bankCode = '', _bankName = '', _found = '';
  List<_Json> _saved = [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.item;
    if (p != null) {
      _kind = _s(p['kind']); _type = _s(p['type']); _to.text = _s(p['to']); _bankCode = _s(p['bankCode']); _bankName = _s(p['bankName']); _found = _s(p['name']); _label.text = _s(p['label']);
      _value.text = _plain(_n(p['value'])); if (_n(p['max']) > 0) _max.text = _plain(_n(p['max']));
    }
    widget.api.saved().then((l) { if (mounted) setState(() => _saved = l); });
  }
  @override
  void dispose() { _to.dispose(); _value.dispose(); _max.dispose(); _label.dispose(); super.dispose(); }

  void _other() => setState(() { _found = ''; _error = null; });

  Future<void> _check() async {
    FocusScope.of(context).unfocus();
    final to = _to.text.trim();
    if (_kind == 'bank' && _bankCode.isEmpty) { setState(() => _error = 'Choose the bank.'); return; }
    if (_kind == 'bank' && to.length != 10) { setState(() => _error = 'An account number has 10 digits.'); return; }
    if (to.isEmpty) { setState(() => _error = 'Enter the XameID.'); return; }
    final kind = _kind, bank = _bankCode;
    setState(() { _busy = true; _error = null; });
    final r = await widget.api.post('check', {'kind': kind, 'to': to, 'bankCode': bank, 'bankName': _bankName});
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (kind != _kind || bank != _bankCode || to != _to.text.trim()) return; // changed while we were checking
      if (r['success'] == true) { _found = _s(r['name']); } else { _error = _s(r['message']); }
    });
  }

  Future<void> _pickBank() async {
    List<_Json> banks;
    setState(() { _busy = true; _error = null; });
    try { banks = await widget.api.banks(); } catch (_) { banks = []; }
    if (!mounted) return;
    setState(() { _busy = false; if (banks.isEmpty) _error = 'Could not load the banks. Please try again.'; });
    if (banks.isEmpty) return;
    final b = await _choose('Choose the bank', [for (final x in banks) [_s(x['code']), _s(x['name']), '']]);
    if (b != null && mounted) setState(() { _bankCode = b[0]; _bankName = b[1]; _found = ''; });
  }

  Future<void> _pickContact() async {
    final c = await _choose('Choose a contact', [for (final x in widget.contacts) if ((x['id'] ?? '').isNotEmpty && x['id'] != widget.api.userId) [x['id']!, (x['name'] ?? '').isEmpty ? x['id']! : x['name']!, x['id']!]]);
    if (c == null || !mounted) return;
    setState(() { _to.text = c[0]; _found = ''; });
    await _check();
  }

  Future<void> _pickSaved() async {
    final c = await _choose('Saved accounts', [for (var i = 0; i < _saved.length; i++) ['$i', _s(_saved[i]['accountName']), '${_s(_saved[i]['bankName'])} · ${_s(_saved[i]['accountNumber'])}']]);
    if (c == null || !mounted) return;
    final b = _saved[int.parse(c[0])];
    setState(() { _to.text = _s(b['accountNumber']); _bankCode = _s(b['bankCode']); _bankName = _s(b['bankName']); _found = ''; });
    await _check();
  }

  // Each row is [value, title, line under it]
  Future<List<String>?> _choose(String title, List<List<String>> rows) {
    var q = '';
    return showModalBottomSheet<List<String>>(
        context: context, isScrollControlled: true, backgroundColor: _card,
        builder: (_) {
          return StatefulBuilder(builder: (ctx, set) {
            final l = rows.where((r) => '${r[1]} ${r[2]}'.toLowerCase().contains(q)).toList();
            return SafeArea(child: Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: SizedBox(height: MediaQuery.of(ctx).size.height * 0.6, child: Column(children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _head(title),
                  TextField(style: const TextStyle(color: Colors.white), decoration: _dec('Search'), onChanged: (v) => set(() => q = v.trim().toLowerCase())),
                ])),
                Expanded(child: l.isEmpty ? const Center(child: Text('Nothing found.', style: TextStyle(color: _muted)))
                    : ListView.builder(itemCount: l.length, itemBuilder: (_, i) => ListTile(
                        title: Text(l[i][1], style: const TextStyle(color: Colors.white, fontSize: 14)),
                        subtitle: l[i][2].isEmpty ? null : Text(l[i][2], style: const TextStyle(color: _muted, fontSize: 12)),
                        onTap: () => Navigator.pop(ctx, l[i])))),
              ])),
            ));
          });
        },
      );
  }

  void _save() {
    final v = double.tryParse(_value.text) ?? 0, top = double.tryParse(_max.text) ?? 0, low = _n(widget.data['minAmount']), high = _n(widget.data['maxAmount']);
    String? problem;
    if (_found.isEmpty) { problem = 'Check the name first.'; }
    else if (_type == 'fixed' && (v < low || v > high)) { problem = 'The amount must be between ${_naira(low)} and ${_naira(high)}.'; }
    else if (_type == 'percent' && (v <= 0 || v > 100)) { problem = 'A percentage must be between 0.01 and 100.'; }
    else if (_type == 'percent' && _max.text.isNotEmpty && top != 0 && (top < low || top > high)) { problem = 'The maximum must be between ${_naira(low)} and ${_naira(high)}.'; }
    setState(() => _error = problem);
    if (problem != null) return;
    Navigator.of(context).pop(<String, dynamic>{'kind': _kind, 'to': _to.text.trim(), 'bankCode': _kind == 'bank' ? _bankCode : '', 'bankName': _kind == 'bank' ? _bankName : '',
      'name': _found, 'type': _type, 'value': v, 'max': _type == 'percent' ? top : 0, 'label': _label.text.trim()});
  }

  @override
  Widget build(BuildContext context) {
    final bank = _kind == 'bank', percent = _type == 'percent';
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar(widget.item == null ? 'Add a person' : 'Change this person'),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        _box([
          _head('Where should the money go?'),
          _chips(_kind, const [['xame', 'XamePay user'], ['bank', 'Bank account']], _busy ? null : (v) { if (v != _kind) setState(() { _kind = v; _to.clear(); _found = ''; _error = null; }); }),
          const SizedBox(height: 12),
          if (bank) ...[
            if (_saved.isNotEmpty) TextButton.icon(onPressed: _busy ? null : _pickSaved, icon: const Icon(Icons.bookmark_outline, size: 18, color: _gold), label: const Text('Use a saved account', style: TextStyle(color: _gold))),
            OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24), minimumSize: const Size.fromHeight(46)),
                onPressed: _busy ? null : _pickBank, child: Text(_bankName.isEmpty ? 'Choose the bank' : _bankName)),
            const SizedBox(height: 10),
          ] else if (widget.contacts.isNotEmpty)
            TextButton.icon(onPressed: _busy ? null : _pickContact, icon: const Icon(Icons.people_outline, size: 18, color: _gold), label: const Text('Choose from my contacts', style: TextStyle(color: _gold))),
          TextField(
            controller: _to, enabled: !_busy, maxLength: bank ? 10 : 40, style: const TextStyle(color: Colors.white, fontSize: 16),
            keyboardType: bank ? TextInputType.number : TextInputType.text,
            inputFormatters: [FilteringTextInputFormatter.allow(bank ? RegExp(r'\d') : RegExp(r'[A-Za-z0-9_-]'))],
            decoration: _dec(bank ? 'Account number' : 'XameID'),
            onChanged: (v) { if (_found.isNotEmpty || _error != null) _other(); if (bank && v.length == 10 && _bankCode.isNotEmpty) _check(); },
          ),
          const SizedBox(height: 10),
          if (_found.isNotEmpty)
            Row(children: [const Icon(Icons.check_circle, color: _green, size: 18), const SizedBox(width: 8), Expanded(child: Text(_found, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)))])
          else
            OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: _gold, side: const BorderSide(color: _gold), minimumSize: const Size.fromHeight(44)),
                onPressed: _busy ? null : _check, child: Text(_busy ? 'Please wait…' : 'Check the name')),
        ]),
        _box([
          _head('How much?'),
          _chips(_type, const [['fixed', 'Fixed amount'], ['percent', 'Percentage']], _busy ? null : (v) { if (v != _type) setState(() { _type = v; _value.clear(); _error = null; }); }),
          const SizedBox(height: 12),
          TextField(controller: _value, enabled: !_busy, keyboardType: _number, inputFormatters: _money, style: const TextStyle(color: Colors.white, fontSize: 16),
              decoration: percent ? _dec('Percentage of my wallet', suffix: '%') : _dec('Amount', prefix: '₦ ')),
          if (percent) ...[
            const SizedBox(height: 10),
            TextField(controller: _max, enabled: !_busy, keyboardType: _number, inputFormatters: _money, style: const TextStyle(color: Colors.white, fontSize: 16), decoration: _dec('Never more than (optional)', prefix: '₦ ')),
            _note('We use your wallet balance on the payment day. With ₦100,000 in your wallet, 10% sends ₦10,000.'),
          ],
        ]),
        _box([
          _head('What is it for? (optional)'),
          _chips(_label.text, const [['Children', 'Children'], ['Parents', 'Parents'], ['Family', 'Family'], ['Salary', 'Salary'], ['Rent', 'Rent']], _busy ? null : (v) => setState(() => _label.text = _label.text == v ? '' : v)),
          const SizedBox(height: 10),
          TextField(controller: _label, enabled: !_busy, maxLength: 20, style: const TextStyle(color: Colors.white), decoration: _dec('Or type your own'), onChanged: (_) => setState(() {})),
        ]),
        _problem(_error),
        _mainButton(widget.item == null ? 'Add this person' : 'Save this person', _busy, _save),
      ])),
    );
  }
}

class _Review extends StatefulWidget {
  final _Api api; final _Json data, body, answer; final String? editId; final String clientRef;
  const _Review({required this.api, required this.data, required this.body, required this.answer, required this.clientRef, this.editId});
  @override
  State<_Review> createState() => _ReviewState();
}

class _ReviewState extends State<_Review> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    final n = _list(widget.answer['people']).length, once = widget.body['cadence'] == 'once';
    final pin = await _askPin(context, widget.api, 'Confirm this schedule?', '${_people(n)} will be paid automatically ${once ? 'on' : 'from'} ${_nice(widget.body['startDate'])}.');
    if (pin == null || !mounted) return;
    setState(() { _busy = true; _error = null; });
    final r = await widget.api.post(widget.editId == null ? 'create' : 'update', {...widget.body, 'pin': pin, if (widget.editId == null) 'clientRef': widget.clientRef else 'id': widget.editId});
    if (!mounted) return;
    if (r['success'] == true) {
      Navigator.of(context).pop(r['duplicate'] == true ? 'This schedule was already saved. Open it to check or change it.' : 'Saved. Next payment: ${_nice(_map(r['schedule'])['nextDate'])}.');
      return;
    }
    setState(() { _busy = false; _error = _s(r['message']); });
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.body, people = _list(widget.answer['people']), v = _map(widget.answer['preview']), items = _list(v['items']);
    final ok = v['ok'] == true, percent = people.any((p) => p['type'] == 'percent'), once = b['cadence'] == 'once';
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Check before you confirm'),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        _box([
          _line('How often', _often(_s(b['cadence']))),
          _line(once ? 'Date' : 'First payment', '${_nice(b['startDate'])}, ${_s(widget.data['time'])}', color: _gold),
          if (_s(b['endDate']).isNotEmpty) _line('Ends', _nice(b['endDate'])),
          if (_n(b['keep']) > 0) _line('Always keep in wallet', _naira(_n(b['keep']))),
        ]),
        _box([
          _head(percent ? 'With today’s balance of ${_naira(_n(v['balance']))}' : 'Each time'),
          for (var i = 0; i < people.length; i++) _Person(p: people[i],
              right: i < items.length && _n(items[i]['amount']) > 0 ? _naira(_n(items[i]['amount'])) : _share(people[i]),
              under: i < items.length && _n(items[i]['amount']) > 0 ? '${people[i]['type'] == 'percent' ? '${_plain(_n(people[i]['value']))}% · ' : ''}fee ${_naira(_n(items[i]['fee']))}' : i < items.length && _s(items[i]['note']).isNotEmpty ? 'below ${_naira(_n(widget.data['minAmount']))}' : null),
          const Divider(color: Colors.white12),
          if (ok) _line('Fees', _naira(_n(v['fees']))),
          if (ok) _line('Total', _naira(_n(v['total'])), color: _gold, bold: true),
          if (!ok && _n(v['need']) > 0) _line('Needed in your wallet', _naira(_n(v['need'])), color: _gold, bold: true),
          if (v['reduced'] == true) _note('The percentages were reduced a little, so the fees fit too.'),
          if (percent) _note('Percentages use your balance on the payment day, so these amounts will change.'),
        ]),
        if (!ok) _box([Text('Your wallet has ${_naira(_n(v['balance']))} now, which is too little. You can still save this and add money before the date.', style: const TextStyle(color: _red, fontSize: 13, height: 1.4))]),
        _box([
          const Text('Please check every name and amount. Payments go out by themselves, and a completed payment cannot be taken back.', style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4)),
          _note('If your wallet is too low on the day, nobody is paid. We tell you and try every hour until midnight. You can pause or cancel at any time before a payment goes out.'),
        ]),
        _problem(_error),
        _mainButton('Confirm with PIN', _busy, _confirm),
      ])),
    );
  }
}
