import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TextSize { small, medium, large, extraLarge }

enum ColorBlindMode { normal, deuteranopia, protanopia, tritanopia }

enum NoteSort { recentlyEdited, newest, oldest, alphabetical }

enum NotesView { grid, list }

extension TextSizeX on TextSize {
  double get scale => switch (this) {
        TextSize.small => 0.9,
        TextSize.medium => 1.0,
        TextSize.large => 1.15,
        TextSize.extraLarge => 1.3,
      };

  String get label => switch (this) {
        TextSize.small => 'Small',
        TextSize.medium => 'Default',
        TextSize.large => 'Large',
        TextSize.extraLarge => 'Extra large',
      };
}

extension ColorBlindModeX on ColorBlindMode {
  String get label => switch (this) {
        ColorBlindMode.normal => 'Standard',
        ColorBlindMode.deuteranopia => 'Deuteranopia',
        ColorBlindMode.protanopia => 'Protanopia',
        ColorBlindMode.tritanopia => 'Tritanopia',
      };

  String get description => switch (this) {
        ColorBlindMode.normal => 'Violet & cyan accents',
        ColorBlindMode.deuteranopia => 'Green-weak · blue & amber',
        ColorBlindMode.protanopia => 'Red-weak · blue & amber',
        ColorBlindMode.tritanopia => 'Blue-weak · rose & teal',
      };
}

extension NoteSortX on NoteSort {
  String get label => switch (this) {
        NoteSort.recentlyEdited => 'Recently edited',
        NoteSort.newest => 'Newest first',
        NoteSort.oldest => 'Oldest first',
        NoteSort.alphabetical => 'Title A–Z',
      };
}

/// User preferences, persisted locally.
class SettingsProvider extends ChangeNotifier {
  TextSize _textSize = TextSize.medium;
  ColorBlindMode _colorBlindMode = ColorBlindMode.normal;
  bool _darkMode = true;
  bool _highContrast = false;
  bool _reduceMotion = false;
  NoteSort _sort = NoteSort.recentlyEdited;
  NotesView _view = NotesView.grid;

  TextSize get textSize => _textSize;
  ColorBlindMode get colorBlindMode => _colorBlindMode;
  bool get darkMode => _darkMode;
  bool get highContrast => _highContrast;
  bool get reduceMotion => _reduceMotion;
  NoteSort get sort => _sort;
  NotesView get view => _view;
  double get textScale => _textSize.scale;

  SharedPreferences? _prefs;

  Future<void> load() async {
    final p = _prefs = await SharedPreferences.getInstance();
    _textSize = _byName(TextSize.values, p.getString('text_size'), TextSize.medium);
    _colorBlindMode = _byName(ColorBlindMode.values, p.getString('color_blind_mode'), ColorBlindMode.normal);
    _darkMode = p.getBool('dark_mode') ?? true;
    _highContrast = p.getBool('high_contrast') ?? false;
    _reduceMotion = p.getBool('reduce_motion') ?? false;
    _sort = _byName(NoteSort.values, p.getString('note_sort'), NoteSort.recentlyEdited);
    _view = _byName(NotesView.values, p.getString('notes_view'), NotesView.grid);
    notifyListeners();
  }

  static T _byName<T extends Enum>(List<T> values, String? name, T fallback) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  void setTextSize(TextSize v) => _set(() => _textSize = v, (p) => p.setString('text_size', v.name));
  void setColorBlindMode(ColorBlindMode v) =>
      _set(() => _colorBlindMode = v, (p) => p.setString('color_blind_mode', v.name));
  void setDarkMode(bool v) => _set(() => _darkMode = v, (p) => p.setBool('dark_mode', v));
  void setHighContrast(bool v) => _set(() => _highContrast = v, (p) => p.setBool('high_contrast', v));
  void setReduceMotion(bool v) => _set(() => _reduceMotion = v, (p) => p.setBool('reduce_motion', v));
  void setSort(NoteSort v) => _set(() => _sort = v, (p) => p.setString('note_sort', v.name));
  void setView(NotesView v) => _set(() => _view = v, (p) => p.setString('notes_view', v.name));

  void _set(VoidCallback apply, Future<bool> Function(SharedPreferences) persist) {
    apply();
    notifyListeners();
    final p = _prefs;
    if (p != null) persist(p);
  }
}
