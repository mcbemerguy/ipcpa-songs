import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../model/song.dart';

class SongCatalogLoader {
  const SongCatalogLoader();

  static const List<String> _catalogAssetPaths = [
    'generated/songs.private.json',
    'generated/songs.public.json',
  ];

  Future<List<Song>> load() async {
    for (final assetPath in _catalogAssetPaths) {
      try {
        final rawJson = await rootBundle.loadString(assetPath);
        return parseSongs(rawJson, assetPath: assetPath);
      } on FlutterError {
        continue;
      }
    }

    throw const FormatException(
      'Nenhum catálogo encontrado em generated/songs.private.json ou generated/songs.public.json.',
    );
  }

  List<Song> parseSongs(String rawJson, {String assetPath = 'catálogo'}) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final songsJson = decoded['songs'] as List<dynamic>?;
    if (songsJson == null) {
      throw FormatException('Campo songs ausente em $assetPath.');
    }

    final songs =
        songsJson
            .map((entry) => Song.fromJson(entry as Map<String, dynamic>))
            .toList(growable: false)
          ..sort((left, right) => left.number.compareTo(right.number));

    if (songs.isEmpty) {
      throw FormatException('Nenhum cântico encontrado em $assetPath.');
    }

    return songs;
  }
}
