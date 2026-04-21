import 'package:flutter_test/flutter_test.dart';
import 'package:ipcpa_songs/app/app_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loadLyricsFontSize returns the default value when unset', () async {
    SharedPreferences.setMockInitialValues({});

    final preferences = await AppPreferences.load();

    expect(
      preferences.loadLyricsFontSize(),
      AppPreferences.defaultLyricsFontSize,
    );
  });

  test('saveLyricsFontSize persists the selected value', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await AppPreferences.load();

    await preferences.saveLyricsFontSize(22);

    final reloadedPreferences = await AppPreferences.load();
    expect(reloadedPreferences.loadLyricsFontSize(), 22);
  });
}
