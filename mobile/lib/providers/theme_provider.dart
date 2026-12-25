import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemePreset {
  final String name;
  final Color color;
  const ThemePreset(this.name, this.color);
}

class ThemeProvider extends ChangeNotifier {
  static const String _prefKey = 'custom_accent_color';
  static const Color defaultColor = Color(0xFF0F172A);

  static const List<ThemePreset> presets = [
    ThemePreset('Midnight Slate', Color(0xFF0F172A)),
    ThemePreset('Indigo', Color(0xFF4F46E5)),
    ThemePreset('Emerald', Color(0xFF059669)),
    ThemePreset('Rose', Color(0xFFE11D48)),
    ThemePreset('Sky Blue', Color(0xFF0284C7)),
    ThemePreset('Violet', Color(0xFF7C3AED)),
    ThemePreset('Amber', Color(0xFFD97706)),
    ThemePreset('Teal', Color(0xFF0D9488)),
  ];

  Color _accentColor = defaultColor;
  Color get accentColor => _accentColor;

  String get hexCode =>
      '#${_accentColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_prefKey);
    if (saved != null) {
      _accentColor = Color(saved);
      notifyListeners();
    }
  }

  Future<void> setAccentColor(Color color) async {
    _accentColor = color;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefKey, color.toARGB32());
  }

  Future<void> reset() => setAccentColor(defaultColor);
}
