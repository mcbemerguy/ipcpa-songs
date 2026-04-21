import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipcpa_songs/features/songbook/model/song.dart';
import 'package:ipcpa_songs/features/songbook/presentation/song_reader_screen.dart';

void main() {
  const songs = <Song>[
    Song(
      number: 1,
      title: 'Cântico 1',
      aliases: [],
      lyrics: 'Linha 1',
      stanzas: ['Linha 1'],
    ),
    Song(
      number: 2,
      title: 'Cântico 2',
      aliases: [],
      lyrics: 'Linha 2',
      stanzas: ['Linha 2'],
    ),
  ];

  Widget buildTestApp({
    List<Song> testSongs = songs,
    int? initialSongNumber,
    double lyricsFontSize = 20,
    ValueChanged<double>? onLyricsFontSizeChanged,
    ValueChanged<int>? onCurrentSongChanged,
  }) {
    return MaterialApp(
      home: SongReaderScreen(
        songs: testSongs,
        themeMode: ThemeMode.light,
        lyricsFontSize: lyricsFontSize,
        onThemeModeChanged: (_) {},
        onLyricsFontSizeChanged: onLyricsFontSizeChanged ?? (_) {},
        onCurrentSongChanged: onCurrentSongChanged ?? (_) {},
        initialSongNumber: initialSongNumber,
      ),
    );
  }

  testWidgets('first back press shows exit confirmation', (tester) async {
    await tester.pumpWidget(buildTestApp());

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(find.text('Pressione voltar novamente para sair'), findsOneWidget);
  });

  testWidgets('search icon opens browser with header search field', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp());

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Cântico 1'), findsOneWidget);
  });

  testWidgets('browser uses the shared font size for song titles', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp(lyricsFontSize: 24));

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();

    final titleText = tester.widget<Text>(find.text('Cântico 1'));
    expect(titleText.style?.fontSize, 24);
  });

  testWidgets('browser reserves width for three-digit song numbers', (
    tester,
  ) async {
    const threeDigitSongs = <Song>[
      Song(
        number: 123,
        title: 'Cântico 123',
        aliases: [],
        lyrics: 'Linha 123',
        stanzas: ['Linha 123'],
      ),
    ];

    await tester.pumpWidget(
      buildTestApp(testSongs: threeDigitSongs, lyricsFontSize: 28),
    );

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();

    final numberAncestors = tester.widgetList<SizedBox>(
      find.ancestor(of: find.text('123'), matching: find.byType(SizedBox)),
    );
    expect(numberAncestors.any((box) => box.width == 52), isTrue);
  });

  testWidgets('pinching while browser is open updates the shared font size', (
    tester,
  ) async {
    double? changedFontSize;

    await tester.pumpWidget(
      buildTestApp(
        onLyricsFontSizeChanged: (fontSize) {
          changedFontSize = fontSize;
        },
      ),
    );

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();

    final listCenter = tester.getCenter(find.byType(ListView));
    final firstGesture = await tester.startGesture(
      listCenter - const Offset(30, 0),
      pointer: 1,
    );
    final secondGesture = await tester.startGesture(
      listCenter + const Offset(30, 0),
      pointer: 2,
    );

    await tester.pump();

    await firstGesture.moveBy(const Offset(-24, 0));
    await secondGesture.moveBy(const Offset(24, 0));
    await tester.pump();

    await firstGesture.up();
    await secondGesture.up();
    await tester.pumpAndSettle();

    expect(changedFontSize, isNotNull);
    expect(changedFontSize, greaterThan(20));
  });

  testWidgets('back closes browser before showing exit confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp());

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
    expect(find.text('Pressione voltar novamente para sair'), findsNothing);
  });

  testWidgets('browser list is prepositioned before first open', (
    tester,
  ) async {
    final manySongs = List<Song>.generate(
      80,
      (index) => Song(
        number: index + 1,
        title: 'Cântico ${index + 1}',
        aliases: const [],
        lyrics: 'Linha ${index + 1}',
        stanzas: ['Linha ${index + 1}'],
      ),
    );

    await tester.pumpWidget(
      buildTestApp(testSongs: manySongs, initialSongNumber: 40),
    );
    await tester.pumpAndSettle();

    final hiddenListOffset = tester
        .widget<ListView>(find.byType(ListView))
        .controller!
        .offset;
    expect(hiddenListOffset, greaterThan(0));

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();

    final firstOpenOffset = tester
        .widget<ListView>(find.byType(ListView))
        .controller!
        .offset;
    expect(firstOpenOffset, hiddenListOffset);
  });

  testWidgets('browser panel stays hidden until centered', (tester) async {
    final manySongs = List<Song>.generate(
      80,
      (index) => Song(
        number: index + 1,
        title: 'Cântico ${index + 1}',
        aliases: const [],
        lyrics: 'Linha ${index + 1}',
        stanzas: ['Linha ${index + 1}'],
      ),
    );

    await tester.pumpWidget(
      buildTestApp(testSongs: manySongs, initialSongNumber: 40),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pump();

    final browserOpacity = tester
        .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
        .firstWhere(
          (widget) => widget.duration == const Duration(milliseconds: 90),
        );
    expect(browserOpacity.opacity, 0);

    await tester.pump();
    await tester.pump();

    final revealedBrowserOpacity = tester
        .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
        .firstWhere(
          (widget) => widget.duration == const Duration(milliseconds: 90),
        );
    expect(revealedBrowserOpacity.opacity, 1);
  });

  testWidgets('reopening browser recenters the current song', (tester) async {
    final manySongs = List<Song>.generate(
      80,
      (index) => Song(
        number: index + 1,
        title: 'Cântico ${index + 1}',
        aliases: const [],
        lyrics: 'Linha ${index + 1}',
        stanzas: ['Linha ${index + 1}'],
      ),
    );

    await tester.pumpWidget(
      buildTestApp(testSongs: manySongs, initialSongNumber: 40),
    );

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();

    final listViewFinder = find.byType(ListView);
    final firstOpenOffset = tester
        .widget<ListView>(listViewFinder)
        .controller!
        .offset;
    expect(firstOpenOffset, greaterThan(0));

    await tester.drag(listViewFinder, const Offset(0, 1200));
    await tester.pumpAndSettle();

    final afterManualScrollOffset = tester
        .widget<ListView>(listViewFinder)
        .controller!
        .offset;
    expect(afterManualScrollOffset, lessThan(firstOpenOffset));

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.library_music));
    await tester.pumpAndSettle();

    final secondOpenOffset = tester
        .widget<ListView>(listViewFinder)
        .controller!
        .offset;
    expect(secondOpenOffset, greaterThan(afterManualScrollOffset));
  });

  testWidgets('horizontal swipe changes songs', (tester) async {
    final selectedSongs = <int>[];

    await tester.pumpWidget(
      buildTestApp(
        onCurrentSongChanged: (songNumber) {
          selectedSongs.add(songNumber);
        },
      ),
    );

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(-240, 0),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(SingleChildScrollView), const Offset(240, 0));
    await tester.pumpAndSettle();

    expect(selectedSongs, [2, 1]);
  });

  testWidgets('vertical drag does not change songs', (tester) async {
    final selectedSongs = <int>[];

    await tester.pumpWidget(
      buildTestApp(
        onCurrentSongChanged: (songNumber) {
          selectedSongs.add(songNumber);
        },
      ),
    );

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(24, -240),
    );
    await tester.pumpAndSettle();

    expect(selectedSongs, isEmpty);
  });
}
