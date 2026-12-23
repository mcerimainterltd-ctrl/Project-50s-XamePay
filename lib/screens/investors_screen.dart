// lib/screens/investors_screen.dart
// XAMEPAY_INVESTORS_UI_V1: investor opportunities. Shows offers and records interest; no money is taken here.
// The button stays hidden until the server makes it visible.
import 'dart:convert';
import 'dart:math' show pow;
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
// XAMEPAY_INVEST_TERMS_UI_V1
String _pct(num v) => NumberFormat('0.##', 'en_US').format(v);
// XAMEPAY_INVEST_WORDS_V1 XAMEPAY_INVEST_LABEL_V1
// XAMEPAY_INVEST_GROW_UI_V1: with 'grow', each year's interest joins the investment and earns the next year
num _grown(num amount, num monthlyRate, num years) => amount * pow(1 + monthlyRate * 12 / 100, years);
String _payoutText(String p) => p == 'grow' ? 'Added to the investment' : 'Paid into the wallet';
String _yearsText(num n) => n == 1 ? '1 year' : '${_pct(n)} years';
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
class InvestorsEntry extends StatefulWidget { // XAMEPAY_CARD_ROW_V1: must sit directly in a Row
  final String serverUrl, userId, refreshKey;
  final ValueChanged<bool> onVisible;
  const InvestorsEntry({super.key, required this.serverUrl, required this.userId, required this.refreshKey, required this.onVisible});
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
      if (mounted && d['success'] == true) {
        setState(() => _visible = d['visible'] == true);
        widget.onVisible(_visible);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Expanded(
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
          child: const Text('📈 Invest', maxLines: 1,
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
          if (_n(x['monthlyRate']) > 0) _line('Interest', '${_pct(_n(x['monthlyRate']))}% a month', color: _gold),
          if (_s(x['agreement']).isEmpty) _line('Risk', _s(x['risk']), color: _riskColor(_s(x['risk']))),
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
      appBar: _bar('Become an Investor'),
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
                      child: Text('Please read the details and risks before you invest.',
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
  late _Json? _accepted = widget.item['accepted'] is Map ? _Json.from(widget.item['accepted'] as Map) : null;
  late int _years = _n(_accepted?['years'] ?? widget.item['minYears']).toInt();
  late String _payout = _s(_accepted?['payout']) == 'grow' ? 'grow' : 'yearly';
  bool get _hasAgreement => _s(widget.item['agreement']).isNotEmpty;

  void _viewMine() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _AgreementPage(
      text: _s(_accepted?['agreement']), amount: _mine, years: _n(_accepted?['years']),
      rate: _n(_accepted?['monthlyRate']), notice: _n(_accepted?['noticeMonths']), payout: _s(_accepted?['payout']), acceptedAt: _date(_accepted?['acceptedAt']))));

  @override
  void dispose() { _amount.dispose(); super.dispose(); }

  Future<void> _send({bool remove = false}) async {
    final least = _n(widget.item['minAmount']) > 0 ? _n(widget.item['minAmount']) : 1;
    final value = double.tryParse(_amount.text) ?? 0;
    if (!remove && value < least) { setState(() => _error = 'Enter an amount of ${_naira(least)} or more.'); return; }
    final most = _n(widget.item['maxAmount']);
    if (!remove && most > 0 && value > most) { setState(() => _error = 'The highest amount is ${_naira(most)}.'); return; }
    FocusScope.of(context).unfocus();
    final x = widget.item;
    if (!remove && _hasAgreement) {
      final agreed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _AgreementPage(
          text: _s(x['agreement']), amount: value, years: _years,
          rate: _n(x['monthlyRate']), notice: _n(x['noticeMonths']), payout: _payout)));
      if (agreed != true || !mounted) return;
    }
    setState(() { _busy = true; _error = null; });
    _Json? r;
    try {
      r = await widget.api.interest({'id': widget.item['id'], if (remove) 'remove': true else 'amount': value,
        if (!remove && _hasAgreement) 'years': _years, if (!remove && _hasAgreement) 'agreementId': x['agreementId'],
        if (!remove && _hasAgreement) 'payout': _payout});
    } catch (_) {}
    if (!mounted) return;
    final ok = r != null && r['success'] == true;
    final problem = r == null ? 'Connection lost. Please try again.' : _s(r['message'] ?? 'Could not save this.');
    setState(() {
      _busy = false;
      if (ok) {
        _mine = remove ? 0 : value;
        if (remove) { _amount.clear(); _accepted = null; }
        else if (_hasAgreement) {
          _accepted = {'years': _years, 'monthlyRate': x['monthlyRate'], 'noticeMonths': x['noticeMonths'],
            'agreement': x['agreement'], 'payout': _payout, 'acceptedAt': DateTime.now().toIso8601String()};
        }
      } else {
        _error = problem;
      }
    });
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(remove
              ? (_hasAgreement ? 'Your application has been cancelled.' : 'Your interest has been removed.')
              : (_hasAgreement ? 'Thank you. The company will contact you to confirm.' : 'Thank you. We have noted your interest.'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.item, risk = _s(x['risk']);
    final least = _n(x['minAmount']), most = _n(x['maxAmount']), rate = _n(x['monthlyRate']);
    final fewest = _n(x['minYears']).toInt(), longest = _n(x['maxYears']).toInt();
    final typed = double.tryParse(_amount.text) ?? 0;
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar('Opportunity'),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(_s(x['title']), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          _box([
            _line('Offered by', _s(x['provider'])),
            _line('SEC registration', _s(x['secNumber']).isEmpty ? 'Not yet registered' : _s(x['secNumber'])),
            if (!_hasAgreement) _line('Risk', risk, color: _riskColor(risk)),
            if (_s(x['returns']).isNotEmpty) _line('What it may pay', _s(x['returns'])),
            if (_s(x['duration']).isNotEmpty) _line('Money tied up for', _s(x['duration'])),
            if (rate > 0) _line('Interest', '${_pct(rate)}% a month (${_pct(rate * 12)}% a year)', color: _gold),
            if (rate > 0) _line('Every year', _hasAgreement ? 'Take the interest or let it grow' : 'Interest is paid'),
            if (_hasAgreement) _line('Duration', '$fewest to ${_yearsText(longest)}, reviewed every year'),
            if (_hasAgreement) _line('To leave early', '${_pct(_n(x['noticeMonths']))} months\' notice'),
            if (least > 0) _line('Lowest amount', _naira(least)),
            if (most > 0) _line('Highest amount', _naira(most)),
            if (x['closesAt'] != null) _line('Closes', _date(x['closesAt'])),
          ]),
          _box([
            _heading(_hasAgreement ? 'Understand the risk' : 'What could go wrong'),
            Text(_s(x['riskNote']), style: const TextStyle(color: _gold, fontSize: 14, height: 1.5)),
          ]),
          _box([
            _heading('Details'),
            Text(_s(x['details']), style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.5)),
          ]),
          _box([
            _heading(_mine > 0 ? '${_hasAgreement ? 'You applied to invest' : 'You are interested in'} ${_naira(_mine)}' : _hasAgreement ? 'Choose your investment' : 'Are you interested?'),
            if (_accepted != null) ...[
              Text('For ${_yearsText(_n(_accepted!['years']))} at ${_pct(_n(_accepted!['monthlyRate']))}% a month. '
                  'You accepted the agreement on ${_date(_accepted!['acceptedAt'])}.',
                  style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4)),
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: _viewMine,
                child: const Text('Read the agreement I accepted', style: TextStyle(color: _gold)),
              ),
            ],
            Text(_hasAgreement
                ? 'Nothing leaves your wallet now. After you accept the agreement, the company will contact you to confirm.'
                : 'Tell us how much you might invest. This is not a commitment, and nothing leaves your wallet. '
                    'XamePay or the provider may contact you about it.',
                style: const TextStyle(color: _muted, fontSize: 13, height: 1.4)),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
              onChanged: (_) => setState(() => _error = null),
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
            if (_hasAgreement) ...[
              const SizedBox(height: 16),
              Text('For how long: ${_yearsText(_years)}', style: const TextStyle(color: Colors.white, fontSize: 14)),
              if (longest > fewest)
                Slider(
                  value: _years.clamp(fewest, longest).toDouble(),
                  min: fewest.toDouble(), max: longest.toDouble(), divisions: longest - fewest,
                  label: _yearsText(_years), activeColor: _gold, inactiveColor: _bg,
                  onChanged: _busy ? null : (v) => setState(() => _years = v.round()),
                ),
              const SizedBox(height: 8),
              const Text('Each year, my interest should:', style: TextStyle(color: Colors.white, fontSize: 14)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final o in const [['yearly', 'Be paid to me'], ['grow', 'Grow with my investment']])
                  ChoiceChip(
                    label: Text(o[1]), selected: _payout == o[0],
                    selectedColor: _gold, backgroundColor: _bg, checkmarkColor: Colors.black,
                    labelStyle: TextStyle(color: _payout == o[0] ? Colors.black : Colors.white, fontSize: 13),
                    onSelected: _busy ? null : (_) => setState(() => _payout = o[0]),
                  ),
              ]),
              if (typed > 0 && rate > 0) ...[
                const SizedBox(height: 8),
                if (_payout == 'grow') ...[
                  _line('Worth after 1 year', _naira(_grown(typed, rate, 1)), color: _gold),
                  if (_years > 1) _line('Worth after ${_yearsText(_years)}', _naira(_grown(typed, rate, _years)), color: _gold),
                ] else ...[
                  _line('Interest each year', _naira(typed * rate * 12 / 100), color: _gold),
                  _line('Interest over ${_yearsText(_years)}', _naira(typed * rate * 12 / 100 * _years)),
                ],
                const Padding(padding: EdgeInsets.only(top: 6),
                    child: Text('If the rate stays the same at each yearly review and the company can pay.',
                        style: TextStyle(color: _muted, fontSize: 12, height: 1.4))),
              ],
            ],
            if (_error != null)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: _red))),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : () => _send(),
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : Text(_hasAgreement ? (_mine > 0 ? 'Change my application' : 'Continue') : _mine > 0 ? 'Update my interest' : 'I\'m interested', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (_mine > 0)
              Center(child: TextButton(
                onPressed: _busy ? null : () => _send(remove: true),
                child: Text(_hasAgreement ? 'Cancel my application' : 'Remove my interest', style: const TextStyle(color: _red)),
              )),
          ]),
        ]),
      ),
    );
  }
}

// The agreement. Opened with acceptedAt it is only for reading; otherwise it returns true when accepted.
class _AgreementPage extends StatefulWidget {
  final String text, acceptedAt, payout;
  final num amount, years, rate, notice;
  const _AgreementPage({required this.text, required this.amount, required this.years, required this.rate, required this.notice, required this.payout, this.acceptedAt = ''});
  @override
  State<_AgreementPage> createState() => _AgreementPageState();
}

class _AgreementPageState extends State<_AgreementPage> {
  bool _read = false;

  @override
  Widget build(BuildContext context) {
    final w = widget, mine = w.acceptedAt.isNotEmpty;
    return Scaffold(
      backgroundColor: _bg,
      appBar: _bar(mine ? 'My agreement' : 'Agreement'),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          _box([
            _heading(mine ? 'What I accepted' : 'Your investment'),
            _line('Amount', _naira(w.amount), color: _gold),
            _line('Duration', _yearsText(w.years)),
            _line('Interest', '${_pct(w.rate)}% a month'),
            _line('Interest each year', _payoutText(w.payout)),
            _line(w.payout == 'grow' ? 'Interest in the first year' : 'Yearly payment', _naira(w.amount * w.rate * 12 / 100)),
            if (w.payout == 'grow') _line('Worth after ${_yearsText(w.years)}', _naira(_grown(w.amount, w.rate, w.years))),
            const Padding(padding: EdgeInsets.only(top: 6),
                child: Text('These amounts assume the rate stays the same at each yearly review and the company can pay.',
                    style: TextStyle(color: _muted, fontSize: 12, height: 1.4))),
            _line('To leave early', '${_pct(w.notice)} months\' notice'),
            if (mine) _line('Accepted on', w.acceptedAt),
          ]),
          _box([Text(w.text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.55))]),
          if (!mine) ...[
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: _gold, checkColor: Colors.black,
              value: _read,
              onChanged: (v) => setState(() => _read = v ?? false),
              title: const Text('I have read this agreement and I understand that I could lose money.',
                  style: TextStyle(color: Colors.white, fontSize: 14, height: 1.4)),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black,
                  disabledBackgroundColor: _card, disabledForegroundColor: _muted, minimumSize: const Size.fromHeight(48)),
              onPressed: _read ? () => Navigator.of(context).pop(true) : null,
              child: const Text('Accept and apply', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ]),
      ),
    );
  }
}
