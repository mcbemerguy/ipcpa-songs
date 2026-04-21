import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/songbook/data/song_catalog_loader.dart';
import '../features/songbook/model/song.dart';
import '../features/songbook/presentation/song_reader_screen.dart';
import 'app_preferences.dart';

class SongbookApp extends StatefulWidget {
  const SongbookApp({
    super.key,
    required this.initialPreferences,
    this.loader = const SongCatalogLoader(),
  });

  final AppPreferences initialPreferences;
  final SongCatalogLoader loader;

  @override
  State<SongbookApp> createState() => _SongbookAppState();
}

class _SongbookAppState extends State<SongbookApp> {
  late Future<List<Song>> _songsFuture;
  late final AppPreferences _preferences;
  late ThemeMode _themeMode;
  int? _lastSongNumber;
  late double _lyricsFontSize;

  @override
  void initState() {
    super.initState();
    _preferences = widget.initialPreferences;
    _themeMode = _preferences.loadThemeMode();
    _lastSongNumber = _preferences.loadLastSongNumber();
    _lyricsFontSize = _preferences.loadLyricsFontSize();
    _songsFuture = widget.loader.load();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Louvando ao Senhor',
      debugShowCheckedModeBanner: false,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      themeMode: _themeMode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: FutureBuilder<List<Song>>(
        future: _songsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _LoadingScreen();
          }
          if (snapshot.hasError) {
            return _ErrorScreen(
              onRetry: _reloadSongs,
              message: snapshot.error.toString(),
            );
          }
          final songs = snapshot.data;
          if (songs == null) {
            return _ErrorScreen(
              onRetry: _reloadSongs,
              message: 'Falha inesperada ao iniciar o aplicativo.',
            );
          }
          return SongReaderScreen(
            songs: songs,
            themeMode: _themeMode,
            lyricsFontSize: _lyricsFontSize,
            initialSongNumber: _lastSongNumber,
            onThemeModeChanged: _setThemeMode,
            onLyricsFontSizeChanged: _setLyricsFontSize,
            onCurrentSongChanged: _setCurrentSongNumber,
          );
        },
      ),
    );
  }

  void _reloadSongs() {
    setState(() {
      _songsFuture = widget.loader.load();
    });
  }

  void _setThemeMode(ThemeMode themeMode) {
    if (_themeMode == themeMode) {
      return;
    }
    setState(() {
      _themeMode = themeMode;
    });
    _preferences.saveThemeMode(themeMode);
  }

  void _setCurrentSongNumber(int songNumber) {
    _lastSongNumber = songNumber;
    _preferences.saveLastSongNumber(songNumber);
  }

  void _setLyricsFontSize(double fontSize) {
    if (_lyricsFontSize == fontSize) {
      return;
    }
    setState(() {
      _lyricsFontSize = fontSize;
    });
    _preferences.saveLyricsFontSize(fontSize);
  }

  ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2C6E91),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      cardTheme: CardThemeData(
        margin: EdgeInsets.zero,
        color: colorScheme.surfaceContainerLow,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Carregando cânticos...',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorScreen extends StatelessWidget {
  const _ErrorScreen({required this.onRetry, required this.message});

  final VoidCallback onRetry;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 16),
              Text(
                'Não foi possível carregar os cânticos.',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onRetry,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
