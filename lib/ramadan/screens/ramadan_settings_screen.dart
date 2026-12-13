import 'package:flutter/material.dart';
import '../../screens/settings_screen.dart';

/// Unified settings entry point — delegates directly to the single SettingsScreen.
class RamadanSettingsScreen extends StatelessWidget {
  const RamadanSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SettingsScreen(isPushed: true);
  }
}
