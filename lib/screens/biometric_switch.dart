// lib/screens/biometric_switch.dart
// XAMEPAY_BIOMETRIC_V1: the Settings switch. Phones that cannot use it are told why (XAMEPAY_BIOMETRIC_WHY_V1).
import 'package:flutter/material.dart';
import '../core/services/biometric_service.dart';

class BiometricSwitch extends StatefulWidget {
  const BiometricSwitch({super.key});
  @override
  State<BiometricSwitch> createState() => _BiometricSwitchState();
}

class _BiometricSwitchState extends State<BiometricSwitch> {
  bool _can = false, _on = false, _busy = false;
  String _msg = '', _why = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final can = await BiometricService.available();
    final why = can ? '' : await BiometricService.whyNot();
    if (await BiometricService.isOn() && !await BiometricService.unchanged()) await BiometricService.turnOff();
    final on = await BiometricService.isOn();
    if (mounted) setState(() { _can = can; _on = on; _why = why; });
  }

  Future<void> _change(bool on) async {
    if (_busy) return;
    setState(() { _busy = true; _msg = ''; });
    var msg = '';
    if (on) {
      final r = await BiometricService.turnOn();
      if (r == BioResult.blocked) msg = 'Too many tries. Unlock your phone with its PIN, then try again.';
      if (r == BioResult.unavailable) msg = 'Could not switch it on. Check the fingerprint or face in your phone settings.';
    } else {
      await BiometricService.turnOff();
    }
    final now = await BiometricService.isOn();
    if (mounted) setState(() { _on = now; _busy = false; _msg = msg; });
  }

  @override
  Widget build(BuildContext context) {
    if (!_can && _why.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: _can ? 6 : 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0E4434),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(children: [
        Icon(BiometricService.faceFirst ? Icons.face : Icons.fingerprint, color: const Color(0xFFE6C978), size: 20),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Open with fingerprint or face', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
          Text(_msg.isNotEmpty ? _msg : !_can ? _why : 'Anyone whose fingerprint or face is saved on this phone can open XamePay',
              style: TextStyle(color: _msg.isNotEmpty ? const Color(0xFFFF8A80) : Colors.white54, fontSize: 12)),
        ])),
        if (_can) Switch(value: _on, onChanged: _busy ? null : _change, activeThumbColor: const Color(0xFFE6C978)),
      ]),
    );
  }
}
