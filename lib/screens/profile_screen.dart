// lib/screens/profile_screen.dart
// XAMEPAY_PROFILE_UI_V1: the user's photo on the wallet screen, and a simple profile page.
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../core/services/auth_service.dart';
import 'support_config.dart';
import 'support_screen.dart'; // XAMEPAGE_SUPPORT_UI_V1

const _bg = Color(0xFF04231B);
const _card = Color(0xFF0A3327);
const _muted = Color(0xFF8FB5A5);
const _gold = Color(0xFFE6C978);
const _red = Color(0xFFFF8A80);

typedef _Json = Map<String, dynamic>;
String _s(dynamic v) => '${v ?? ''}';

Future<_Json> _load(String serverUrl, String userId) async {
  final r = await http.get(
    Uri.parse('$serverUrl/api/wallet/profile').replace(queryParameters: {'userId': userId}),
    headers: await AuthService().authenticatedHeaders(),
  ).timeout(const Duration(seconds: 15));
  return _Json.from(jsonDecode(r.body) as Map);
}

Future<_Json> _save(String serverUrl, _Json body) async {
  final r = await http.post(
    Uri.parse('$serverUrl/api/wallet/profile/photo'),
    headers: await AuthService().authenticatedHeaders(),
    body: jsonEncode(body),
  ).timeout(const Duration(seconds: 60));
  return _Json.from(jsonDecode(r.body) as Map);
}

// A round photo, or the first letter of the name, or a plain person icon.
Widget _avatar(String photo, String name, double size) {
  final letter = name.trim().isEmpty ? '' : name.trim().characters.first.toUpperCase();
  final blank = Center(child: letter.isEmpty
      ? Icon(Icons.person, color: _gold, size: size * 0.6)
      : Text(letter, style: TextStyle(color: _gold, fontSize: size * 0.42, fontWeight: FontWeight.w700)));
  return Container(
    width: size, height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: _card, border: Border.all(color: _gold, width: 1.5)),
    child: ClipOval(child: photo.startsWith('http')
        ? CachedNetworkImage(imageUrl: photo, width: size, height: size, fit: BoxFit.cover,
            placeholder: (_, __) => blank, errorWidget: (_, __, ___) => blank)
        : blank),
  );
}

class ProfileButton extends StatefulWidget {
  final String serverUrl, userId, accountNumber, bankName;
  final VoidCallback onLogout;
  const ProfileButton({super.key, required this.serverUrl, required this.userId,
      required this.accountNumber, required this.bankName, required this.onLogout});
  @override
  State<ProfileButton> createState() => _ProfileButtonState();
}

class _ProfileButtonState extends State<ProfileButton> {
  String _photo = '', _name = '';

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    try {
      final d = await _load(widget.serverUrl, widget.userId);
      if (mounted && d['success'] == true) setState(() { _photo = _s(d['photo']); _name = _s(d['name']); });
    } catch (_) {}
  }

  Future<void> _open() async {
    final logout = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProfileScreen(
        serverUrl: widget.serverUrl, userId: widget.userId, photo: _photo, name: _name,
        accountNumber: widget.accountNumber, bankName: widget.bankName)));
    if (!mounted) return;
    if (logout == true) { widget.onLogout(); } else { _refresh(); }
  }

  @override
  Widget build(BuildContext context) => IconButton(
      tooltip: 'My profile', padding: EdgeInsets.zero, onPressed: _open, icon: _avatar(_photo, _name, 34));
}

class ProfileScreen extends StatefulWidget {
  final String serverUrl, userId, photo, name, accountNumber, bankName;
  const ProfileScreen({super.key, required this.serverUrl, required this.userId, required this.photo,
      required this.name, required this.accountNumber, required this.bankName});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late String _photo = widget.photo, _name = widget.name;
  bool _busy = false;
  int _helpUnread = 0; // XAMEPAGE_SUPPORT_UI_V1

  Future<void> _checkHelp() async {
    final n = await supportUnread(xamePaySupport());
    if (mounted) setState(() => _helpUnread = n);
  }

  Future<void> _openHelp() async {
    await openSupport(context);
    await _checkHelp();
  }

  @override
  void initState() { super.initState(); _refresh(); _checkHelp(); }

  Future<void> _refresh() async {
    try {
      final d = await _load(widget.serverUrl, widget.userId);
      if (mounted && !_busy && d['success'] == true) setState(() { _photo = _s(d['photo']); _name = _s(d['name']); });
    } catch (_) {}
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _choose() async {
    XFile? file;
    try {
      file = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 800, maxHeight: 800, imageQuality: 85, requestFullMetadata: false);
    } catch (_) { _say('Could not open your photos.'); }
    if (file == null) return;
    // Sent even if this page was closed meanwhile, because the app locks itself after 30 seconds away.
    await _send({'photo': base64Encode(await file.readAsBytes())}, 'Your photo has been updated.');
  }

  Future<void> _remove() async {
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      backgroundColor: _card,
      title: const Text('Remove your photo?', style: TextStyle(color: Colors.white, fontSize: 17)),
      content: const Text('It will be removed from XamePay and XamePage.', style: TextStyle(color: _muted)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it', style: TextStyle(color: _gold))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove', style: TextStyle(color: _red))),
      ],
    ));
    if (yes == true) await _send({'remove': true}, 'Your photo has been removed.');
  }

  Future<void> _send(_Json change, String done) async {
    if (_busy) return;
    if (mounted) setState(() => _busy = true);
    _Json? r;
    try { r = await _save(widget.serverUrl, {'userId': widget.userId, ...change}); } catch (_) {}
    if (!mounted) return;
    final d = r;
    setState(() { _busy = false; if (d != null && d['success'] == true) _photo = _s(d['photo']); });
    _say(d == null ? 'Could not save. Check your connection and try again.'
        : d['success'] == true ? done : _s(d['message'] ?? 'Could not save your photo.'));
  }

  Widget _row(String label, String value) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
          ])),
          IconButton(tooltip: 'Copy', icon: const Icon(Icons.copy, color: _gold, size: 20), onPressed: () async {
            await Clipboard.setData(ClipboardData(text: value));
            _say('$label copied.');
          }),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _card, foregroundColor: Colors.white, elevation: 0,
          title: const Text('My Profile', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const SizedBox(height: 8),
            Center(child: Stack(alignment: Alignment.center, children: [
              _avatar(_photo, _name, 112),
              if (_busy) const CircularProgressIndicator(color: _gold),
            ])),
            const SizedBox(height: 12),
            Text(_name, textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
            Wrap(alignment: WrapAlignment.center, children: [
              TextButton(onPressed: _busy ? null : _choose,
                  child: Text(_photo.isEmpty ? 'Add a photo' : 'Change photo', style: const TextStyle(color: _gold))),
              if (_photo.isNotEmpty)
                TextButton(onPressed: _busy ? null : _remove, child: const Text('Remove', style: TextStyle(color: _red))),
            ]),
            const Text('Your photo is the same in XamePay and XamePage.', textAlign: TextAlign.center,
                style: TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 24),
            _row('XameID', widget.userId),
            if (widget.accountNumber.isNotEmpty)
              _row(widget.bankName.isEmpty ? 'Account number' : 'Account number, ${widget.bankName}', widget.accountNumber),
            Material( // XAMEPAGE_SUPPORT_UI_V1
              color: _card, borderRadius: BorderRadius.circular(14),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const Icon(Icons.support_agent, color: _gold),
                title: const Text('Get help', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: Text(_helpUnread > 0 ? '🔴 You have a new reply from support' : 'Report a problem and read our replies',
                    style: const TextStyle(color: _muted, fontSize: 12)),
                trailing: const Icon(Icons.chevron_right, color: _muted),
                onTap: _openHelp,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: _red, side: const BorderSide(color: _red), minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Log out'),
              onPressed: () => Navigator.pop(context, true),
            ),
          ]),
        ),
      );
}
