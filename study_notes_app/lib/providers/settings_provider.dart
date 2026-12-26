
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TextSize { small, medium, large, extraLarge }
enum ColorBlindMode { normal, deuteranopia, protanopia, tritanopia }

class SettingsProvider extends ChangeNotifier {
  static const String _keyTextSize = 'text_size';
  static const String _keyColorBlindMode = 'color_blind_mode';
  static const String _keyDarkMode = 'dark_mode';
  static const String _keyHighContrast = 'high_contrast';

  TextSize _textSize = TextSize.medium;
  ColorBlindMode _colorBlindMode = ColorBlindMode.normal;
  bool _darkMode = false;
  bool _highContrast = false;

  TextSize get textSize => _textSize;
  ColorBlindMode get colorBlindMode => _colorBlindMode;
  bool get darkMode => _darkMode;
  bool get highContrast => _highContrast;

  double get textScaleFactor {
    switch (_textSize) {
      case TextSize.small:
        return 0.85;
      case TextSize.medium:
        return 1.0;
      case TextSize.large:
        return 1.15;
      case TextSize.extraLarge:
        return 1.3;
    }
  }

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _textSize = TextSize.values.byName(prefs.getString(_keyTextSize) ?? 'medium');
    _colorBlindMode = ColorBlindMode.values.byName(prefs.getString(_keyColorBlindMode) ?? 'normal');
    _darkMode = prefs.getBool(_keyDarkMode) ?? false;
    _highContrast = prefs.getBool(_keyHighContrast) ?? false;
    notifyListeners();
  }

  Future<void> setTextSize(TextSize size) async {
    final prefs = await SharedPreferences.getInstance();
    _textSize = size;
    await prefs.setString(_keyTextSize, size.name);
    notifyListeners();
  }

  Future<void> setColorBlindMode(ColorBlindMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    _colorBlindMode = mode;
    await prefs.setString(_keyColorBlindMode, mode.name);
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    _darkMode = value;
    await prefs.setBool(_keyDarkMode, value);
    notifyListeners();
  }

  Future<void> setHighContrast(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    _highContrast = value;
    await prefs.setBool(_keyHighContrast, value);
    notifyListeners();
  }
}

