import 'package:flutter/material.dart';
import '../../screens/reminders_screen.dart';

/// Unified notifications entry point — delegates directly to RemindersScreen.
class RamadanNotificationsScreen extends StatelessWidget {
  const RamadanNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const RemindersScreen();
  }
}
