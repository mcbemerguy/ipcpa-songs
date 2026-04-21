import 'package:flutter_test/flutter_test.dart';
import 'package:ipcpa_songs/features/songbook/model/song.dart';

void main() {
  test('Song.firstLine returns the first non-empty line', () {
    const song = Song(
      number: 1,
      title: 'Título',
      aliases: [],
      lyrics: 'Linha 1\n\nLinha 2',
      stanzas: ['\nLinha 1', 'Linha 2'],
    );

    expect(song.firstLine, 'Linha 1');
  });

  test('Song.searchPreviewSecondaryText avoids duplicate title text', () {
    const song = Song(
      number: 1,
      title: 'Título',
      aliases: ['Título'],
      lyrics: 'Título',
      stanzas: ['Título'],
    );

    expect(song.searchPreviewSecondaryText, isNull);
  });

  test('Song.searchPreviewSecondaryText prefers a distinct alias', () {
    const song = Song(
      number: 243,
      title: 'Cristo Jesus é o meu bom Salvador',
      aliases: ['Cristo Jesus,'],
      lyrics: 'Cristo Jesus é o meu bom Salvador',
      stanzas: ['Cristo Jesus é o meu bom Salvador'],
    );

    expect(song.searchPreviewSecondaryText, 'Cristo Jesus,');
  });
}
