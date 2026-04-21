import '../model/song.dart';

List<Song> filterSongs(List<Song> songs, String rawQuery) {
  final trimmedQuery = rawQuery.trim();
  final normalizedQuery = normalizeForSearch(trimmedQuery);
  if (normalizedQuery.isEmpty) {
    return songs;
  }

  final exactNumberMatches = <Song>[];
  final otherMatches = <Song>[];

  for (final song in songs) {
    final numberText = song.number.toString();
    final matchesNumber = numberText.contains(trimmedQuery);
    final matchesExactNumber = numberText == trimmedQuery;
    final matchesTitle = normalizeForSearch(
      song.title,
    ).contains(normalizedQuery);
    final matchesAliases = song.aliases
        .map(normalizeForSearch)
        .any((alias) => alias.contains(normalizedQuery));
    final matchesLyrics = normalizeForSearch(
      song.lyrics,
    ).contains(normalizedQuery);

    if (matchesExactNumber) {
      exactNumberMatches.add(song);
      continue;
    }

    if (matchesNumber || matchesTitle || matchesAliases || matchesLyrics) {
      otherMatches.add(song);
    }
  }

  return [...exactNumberMatches, ...otherMatches];
}

String normalizeForSearch(String value) {
  final lower = value.toLowerCase();
  final buffer = StringBuffer();

  for (final rune in lower.runes) {
    final character = String.fromCharCode(rune);
    buffer.write(_latinReplacement(character));
  }

  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _latinReplacement(String character) {
  const replacements = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
    'ñ': 'n',
  };
  return replacements[character] ?? character;
}
