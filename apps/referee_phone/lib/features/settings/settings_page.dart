import 'package:flutter/material.dart';

import '../account/account_page.dart';

/// Compatibility entry point for callers that opened the former Settings page.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => const MyAccountPage();
}
