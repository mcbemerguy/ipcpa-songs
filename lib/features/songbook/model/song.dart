class Song {
  const Song({
    required this.number,
    required this.title,
    required this.aliases,
    required this.lyrics,
    required this.stanzas,
  });

  final int number;
  final String title;
  final List<String> aliases;
  final String lyrics;
  final List<String> stanzas;

  String get firstLine {
    for (final stanza in stanzas) {
      for (final line in stanza.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isNotEmpty) {
          return trimmed;
        }
      }
    }
    return title;
  }

  String? get searchPreviewSecondaryText {
    for (final alias in aliases) {
      if (!_equivalentText(alias, title)) {
        return alias.trim();
      }
    }

    final line = firstLine;
    if (_equivalentText(line, title)) {
      return null;
    }
    for (final alias in aliases) {
      if (_equivalentText(line, alias)) {
        return null;
      }
    }
    return line;
  }

  static bool _equivalentText(String a, String b) {
    return _normalizeComparableText(a) == _normalizeComparableText(b);
  }

  static String _normalizeComparableText(String value) {
    final normalized = value.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    return normalized
        .replaceAll(RegExp(r'(?:\s*[.,;:!?-]*\s*\(\d+\s*x\))+\s*$'), '')
        .replaceAll(RegExp(r'[.,;:!?]+$'), '')
        .trim();
  }

  factory Song.fromJson(Map<String, dynamic> json) {
    final aliases = (json['aliases'] as List<dynamic>? ?? const <dynamic>[])
        .map((value) => value.toString())
        .toList(growable: false);
    final stanzas = (json['stanzas'] as List<dynamic>? ?? const <dynamic>[])
        .map((value) => value.toString())
        .toList(growable: false);

    return Song(
      number: json['number'] as int,
      title: json['title'] as String,
      aliases: aliases,
      lyrics: json['lyrics'] as String,
      stanzas: stanzas,
    );
  }
}
