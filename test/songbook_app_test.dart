import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipcpa_songs/app/app_preferences.dart';
import 'package:ipcpa_songs/app/songbook_app.dart';
import 'package:ipcpa_songs/features/songbook/data/song_catalog_loader.dart';
import 'package:ipcpa_songs/features/songbook/model/song.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('uses the persisted theme mode on the first frame', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'dark'});
    final preferences = await AppPreferences.load();

    await tester.pumpWidget(
      SongbookApp(
        initialPreferences: preferences,
        loader: _FakeSongCatalogLoader(),
      ),
    );

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}

class _FakeSongCatalogLoader extends SongCatalogLoader {
  @override
  Future<List<Song>> load() async {
    return const [
      Song(
        number: 1,
        title: 'Cântico 1',
        aliases: [],
        lyrics: 'Linha 1',
        stanzas: ['Linha 1'],
      ),
    ];
  }
}
