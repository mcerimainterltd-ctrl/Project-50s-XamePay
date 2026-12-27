// lib/screens/pin_help.dart
// XAMEPAY_PIN_HELP_UI_V1: "Forgot PIN?" with a code sent to the owner, and "Change PIN" for people who know the old one.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/services/auth_service.dart';

const _card = Color(0xFF062B21);
const _gold = Color(0xFFE6C978);

Future<void> showPinHelp(BuildContext context, String serverUrl, String userId, {required bool forgot, VoidCallback? onDone}) =>
    showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: _card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _PinHelp(serverUrl: serverUrl, userId: userId, forgot: forgot, onDone: onDone),
    );

class _PinHelp extends StatefulWidget {
  final String serverUrl, userId;
  final bool forgot;
  final VoidCallback? onDone;
  const _PinHelp({required this.serverUrl, required this.userId, required this.forgot, this.onDone});
  @override
  State<_PinHelp> createState() => _PinHelpState();
}

class _PinHelpState extends State<_PinHelp> {
  final _first = TextEditingController(), _pin = TextEditingController(), _again = TextEditingController();
  bool _busy = false, _sent = false, _finished = false;
  String? _error, _info;

  @override
  void dispose() { _first.dispose(); _pin.dispose(); _again.dispose(); super.dispose(); }

  Future<Map<String, dynamic>?> _post(String path, Map<String, dynamic> body) async {
    setState(() { _busy = true; _error = null; });
    Map<String, dynamic>? d;
    try {
      final r = await http.post(Uri.parse('${widget.serverUrl}/api/wallet/pin/$path'),
          headers: await AuthService().authenticatedHeaders(),
          body: jsonEncode({'userId': widget.userId, ...body})).timeout(const Duration(seconds: 30));
      final x = jsonDecode(r.body);
      if (x is Map) d = Map<String, dynamic>.from(x);
    } catch (_) {}
    if (!mounted) return null;
    final ok = d != null && d['success'] == true;
    setState(() {
      _busy = false;
      if (!ok) _error = '${d?['message'] ?? 'Check your connection and try again.'}';
    });
    return ok ? d : null;
  }

  Future<void> _sendCode() async {
    final d = await _post('forgot', {});
    if (d != null && mounted) setState(() { _sent = true; _info = '${d['message']}'; });
  }

  Future<void> _save() async {
    final first = _first.text.trim(), pin = _pin.text.trim();
    String? problem;
    if (first.isEmpty) {
      problem = widget.forgot ? 'Enter the code we sent you.' : 'Enter your current PIN.';
    } else if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      problem = 'Your new PIN must be 4 to 6 digits.';
    } else if (pin != _again.text.trim()) {
      problem = 'The two new PINs are not the same.';
    }
    if (problem != null) { setState(() => _error = problem); return; }
    final d = await _post(widget.forgot ? 'reset' : 'change',
        widget.forgot ? {'code': first, 'newPin': pin} : {'oldPin': first, 'newPin': pin});
    if (d == null || !mounted) return;
    setState(() { _finished = true; _info = widget.forgot ? '${d['message']}' : 'Your PIN has been changed.'; });
    widget.onDone?.call();
  }

  Widget _field(TextEditingController c, String label, {bool hide = true}) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextField(
          controller: c, keyboardType: TextInputType.number, obscureText: hide, maxLength: 6,
          style: const TextStyle(color: Colors.white, fontSize: 18, letterSpacing: 4),
          decoration: InputDecoration(filled: false, counterText: '', labelText: label,
              labelStyle: const TextStyle(color: Colors.white54, letterSpacing: 0),
              enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
              focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: _gold))),
        ),
      );

  Widget _button(String text, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(top: 20),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
          onPressed: _busy ? null : onTap,
          child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
              : Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final asking = widget.forgot && !_sent;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.forgot ? 'Forgot PIN' : 'Change PIN', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (_info != null) Text(_info!, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4)),
          if (asking) const Text('We will send a code to the contact on your account. After you set a new PIN, bank and overseas transfers wait 24 hours to keep your money safe. Sending to XamePay users still works.',
              style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4)),
          if (!asking && !_finished) ...[
            _field(_first, widget.forgot ? '6-digit code' : 'Current PIN', hide: !widget.forgot),
            _field(_pin, 'New PIN (4 to 6 digits)'),
            _field(_again, 'New PIN again'),
          ],
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFFFB4A9), fontSize: 13))),
          if (_finished) _button('Done', () => Navigator.of(context).pop())
          else if (asking) _button('Send me a code', _sendCode)
          else _button('Save new PIN', _save),
          if (widget.forgot && _sent && !_finished)
            Center(child: TextButton(onPressed: _busy ? null : _sendCode, child: const Text('Send a new code', style: TextStyle(color: _gold)))),
        ]),
      ),
    );
  }
}
