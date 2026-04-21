import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences {
  AppPreferences(this._sharedPreferences);

  static const double defaultLyricsFontSize = 20;

  static const _themeModeKey = 'theme_mode';
  static const _lastSongNumberKey = 'last_song_number';
  static const _lyricsFontSizeKey = 'lyrics_font_size';

  final SharedPreferences _sharedPreferences;

  static Future<AppPreferences> load() async {
    final sharedPreferences = await SharedPreferences.getInstance();
    return AppPreferences(sharedPreferences);
  }

  ThemeMode loadThemeMode() {
    final value = _sharedPreferences.getString(_themeModeKey);
    return switch (value) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.light,
    };
  }

  Future<void> saveThemeMode(ThemeMode themeMode) {
    final value = switch (themeMode) {
      ThemeMode.dark => 'dark',
      _ => 'light',
    };
    return _sharedPreferences.setString(_themeModeKey, value);
  }

  int? loadLastSongNumber() {
    return _sharedPreferences.getInt(_lastSongNumberKey);
  }

  Future<void> saveLastSongNumber(int songNumber) {
    return _sharedPreferences.setInt(_lastSongNumberKey, songNumber);
  }

  double loadLyricsFontSize() {
    final value = _sharedPreferences.getDouble(_lyricsFontSizeKey);
    if (value == null || value < 16 || value > 28) {
      return defaultLyricsFontSize;
    }
    return value;
  }

  Future<void> saveLyricsFontSize(double fontSize) {
    return _sharedPreferences.setDouble(_lyricsFontSizeKey, fontSize);
  }
}
