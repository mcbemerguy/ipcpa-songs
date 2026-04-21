import 'package:flutter_test/flutter_test.dart';
import 'package:ipcpa_songs/features/songbook/data/song_catalog_loader.dart';

void main() {
  test('parseSongs loads and sorts the catalog', () {
    const rawJson = '''
    {
      "schemaVersion": 1,
      "songs": [
        {
          "number": 2,
          "title": "Segundo",
          "aliases": [],
          "lyrics": "Linha 2",
          "stanzas": ["Linha 2"]
        },
        {
          "number": 1,
          "title": "Primeiro",
          "aliases": ["Um"],
          "lyrics": "Linha 1",
          "stanzas": ["Linha 1"]
        }
      ]
    }
    ''';

    final songs = const SongCatalogLoader().parseSongs(rawJson);

    expect(songs, hasLength(2));
    expect(songs.first.number, 1);
    expect(songs.first.aliases, ['Um']);
    expect(songs.last.number, 2);
  });
}
