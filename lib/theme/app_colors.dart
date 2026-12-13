import 'package:flutter/material.dart';

/// Sana'a Islamic Heritage Design Tokens
class AppColors {
  // ── Core Brand & Heritage Palette ──
  static const Color primary = Color(0xFF174C3C); // Sana'a Mosque Deep Emerald
  static const Color primaryDark = Color(0xFF0F352A);
  static const Color secondary = Color(0xFF286B52); // Lush Highland Green
  static const Color primaryLight = Color(0xFFE7F0EC);

  static const Color accent = Color(0xFFC6A15B); // Qamariya Brass / Gold
  static const Color gold = accent;
  static const Color goldLight = Color(0xFFF5ECD8);

  static const Color heritageBrown = Color(0xFF806047); // Traditional Carved Wood / Yajoor
  static const Color terracotta = heritageBrown;

  // ── Light Surfaces & Typography ──
  static const Color background = Color(0xFFF6F0E4); // Sana'ani Gypsum / Limestone
  static const Color surface = Color(0xFFFFFFFF); // Crisp Surface
  static const Color card = surface;
  static const Color surfaceVariant = Color(0xFFEDE4D3); // Warm Sandstone Fill
  static const Color border = Color(0xFFE2D8C5); // Hairline Sandstone Divider

  static const Color textPrimary = Color(0xFF252B27); // Charcoal Ink
  static const Color textSecondary = Color(0xFF666D68); // Muted Stone Grey

  // ── Semantic & Section Accents ──
  static const Color morning = Color(0xFFC6A15B);
  static const Color evening = Color(0xFF243B5E);
  static const Color success = Color(0xFF286B52);
  static const Color warning = Color(0xFFD97706);
  static const Color destructive = Color(0xFFB54434);
  static const Color white = Colors.white;

  // ── Dark Mode Palette (Old Sana'a Night) ──
  static const Color darkBackground = Color(0xFF0F1613);
  static const Color darkSurface = Color(0xFF18221E);
  static const Color darkCard = darkSurface;
  static const Color darkSurfaceVariant = Color(0xFF202D28);
  static const Color darkBorder = Color(0xFF2B3A34);

  static const Color darkTextPrimary = Color(0xFFF3EDE1);
  static const Color darkTextSecondary = Color(0xFFA2ACA6);
  static const Color darkGold = Color(0xFFD4B06A);
}
