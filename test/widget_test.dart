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

  test(
    'Song.searchPreviewSecondaryText ignores trailing repetition markers',
    () {
      const song = Song(
        number: 149,
        title: 'A melhor oração é o amar',
        aliases: [],
        lyrics: 'A melhor oração é o amar (2X)',
        stanzas: ['A melhor oração é o amar (2X)'],
      );

      expect(song.searchPreviewSecondaryText, isNull);
    },
  );

  test(
    'Song.searchPreviewSecondaryText ignores punctuation before repetition markers',
    () {
      const song = Song(
        number: 173,
        title: 'Ele é realidade',
        aliases: [],
        lyrics: 'Ele é realidade, (2x)',
        stanzas: ['Ele é realidade, (2x)'],
      );

      expect(song.searchPreviewSecondaryText, isNull);
    },
  );
}
