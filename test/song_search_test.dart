import 'package:flutter_test/flutter_test.dart';
import 'package:ipcpa_songs/features/songbook/model/song.dart';
import 'package:ipcpa_songs/features/songbook/search/song_search.dart';

void main() {
  const songs = [
    Song(
      number: 1,
      title: 'Não há Deus maior',
      aliases: ['Nao ha Deus maior'],
      lyrics: 'Não há Deus maior, não há Deus melhor',
      stanzas: ['Não há Deus maior, não há Deus melhor'],
    ),
    Song(
      number: 25,
      title: 'Cristo é suficiente',
      aliases: [],
      lyrics: 'Ele é o meu bom Salvador',
      stanzas: ['Ele é o meu bom Salvador'],
    ),
  ];

  test('normalizeForSearch removes accents', () {
    expect(normalizeForSearch('Não há Deus maior'), 'nao ha deus maior');
  });

  test('filterSongs matches exact number first', () {
    final results = filterSongs(songs, '25');

    expect(results, hasLength(1));
    expect(results.first.number, 25);
  });

  test('filterSongs matches aliases and lyrics', () {
    expect(filterSongs(songs, 'nao ha'), hasLength(1));
    expect(filterSongs(songs, 'bom salvador').first.number, 25);
  });
}
