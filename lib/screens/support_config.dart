// lib/screens/support_config.dart
// XAMEPAGE_SUPPORT_UI_V1: how XamePay opens the shared Get help screens.
import 'package:flutter/material.dart';
import '../core/config/constants.dart';
import '../core/services/auth_service.dart';
import 'support_screen.dart';

SupportConfig xamePaySupport() => SupportConfig(
      serverUrl: AppConstants.serverUrl,
      app: 'xamepay',
      headers: () => AuthService().authenticatedHeaders(),
      style: const SupportStyle(
        bg: Color(0xFF04231B), card: Color(0xFF0A3327), text: Colors.white, muted: Color(0xFF8FB5A5),
        accent: Color(0xFFE6C978), onAccent: Color(0xFF04231B), danger: Color(0xFFFF8A80),
      ),
    );

Future<void> openSupport(BuildContext context) => Navigator.of(context)
    .push<void>(MaterialPageRoute<void>(builder: (_) => SupportScreen(config: xamePaySupport())));
