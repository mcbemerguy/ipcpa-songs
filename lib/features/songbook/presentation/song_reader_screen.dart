import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../model/song.dart';
import '../search/song_search.dart';

const double _browserRowHeight = 60;
const double _browserRowSpacing = 2;
const double _browserNumberWidth = 52;

class SongReaderScreen extends StatefulWidget {
  const SongReaderScreen({
    super.key,
    required this.songs,
    required this.themeMode,
    required this.lyricsFontSize,
    required this.onThemeModeChanged,
    required this.onLyricsFontSizeChanged,
    required this.onCurrentSongChanged,
    this.initialSongNumber,
  });

  final List<Song> songs;
  final ThemeMode themeMode;
  final double lyricsFontSize;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<double> onLyricsFontSizeChanged;
  final ValueChanged<int> onCurrentSongChanged;
  final int? initialSongNumber;

  @override
  State<SongReaderScreen> createState() => _SongReaderScreenState();
}

class _SongReaderScreenState extends State<SongReaderScreen>
    with SingleTickerProviderStateMixin {
  static const double _headerHeight = 72;
  static const double _browserPanelMaxWidth = 400;
  static const double _minLyricsFontSize = 18;
  static const double _maxLyricsFontSize = 28;
  static const double _songSwipeDistanceThreshold = 96;
  static const double _songSwipeDirectionBias = 1.8;
  static const Duration _maxSongSwipeDuration = Duration(milliseconds: 450);
  static const Duration _panelDuration = Duration(milliseconds: 220);
  static const Duration _browserRevealDuration = Duration(milliseconds: 90);
  static const Duration _readerDuration = Duration(milliseconds: 220);
  static const Duration _exitPromptDuration = Duration(seconds: 2);

  late final ScrollController _lyricsScrollController;
  late final ScrollController _browserScrollController;
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  late final AnimationController _lyricsSlideController;
  int _currentIndex = 0;
  int? _previousIndex;
  int _slideDirection = 1;
  bool _browserOpen = false;
  bool _browserPanelVisible = false;
  String _query = '';
  late double _displayedLyricsFontSize;
  final Map<int, Offset> _activeLyricsPointers = <int, Offset>{};
  double? _pinchStartDistance;
  double? _pinchStartFontSize;
  bool _isPinchingLyrics = false;
  int? _songSwipePointer;
  Offset? _songSwipeStartPosition;
  Duration? _songSwipeStartTime;
  bool _isExitArmed = false;
  Timer? _exitPromptTimer;

  Song get _currentSong => widget.songs[_currentIndex];

  List<Song> get _filteredSongs => filterSongs(widget.songs, _query);

  bool get _isDarkMode => widget.themeMode == ThemeMode.dark;

  @override
  void initState() {
    super.initState();
    _lyricsScrollController = ScrollController();
    _browserScrollController = ScrollController();
    _searchController = TextEditingController();
    _searchFocusNode = FocusNode();
    _displayedLyricsFontSize = widget.lyricsFontSize;
    _lyricsSlideController =
        AnimationController(vsync: this, duration: _readerDuration)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted) {
              setState(() {
                _previousIndex = null;
              });
            }
          });
    final initialSongNumber = widget.initialSongNumber;
    if (initialSongNumber != null) {
      final savedIndex = widget.songs.indexWhere(
        (song) => song.number == initialSongNumber,
      );
      if (savedIndex != -1) {
        _currentIndex = savedIndex;
      }
    }
    _searchController.addListener(_handleSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _syncBrowserListPosition();
      }
    });
  }

  @override
  void didUpdateWidget(covariant SongReaderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isPinchingLyrics &&
        oldWidget.lyricsFontSize != widget.lyricsFontSize) {
      _displayedLyricsFontSize = widget.lyricsFontSize;
    }
  }

  @override
  void dispose() {
    _lyricsScrollController.dispose();
    _browserScrollController.dispose();
    _searchController
      ..removeListener(_handleSearchChanged)
      ..dispose();
    _searchFocusNode.dispose();
    _lyricsSlideController.dispose();
    _exitPromptTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope<void>(
      canPop: !_browserOpen && _isExitArmed,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        if (_browserOpen) {
          _closeBrowser();
          return;
        }
        _armExitPrompt();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final browserPanelWidth = math.max(
                280.0,
                math.min(_browserPanelMaxWidth, constraints.maxWidth - 24),
              );

              return Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: _handleLyricsPointerDown,
                onPointerMove: _handleLyricsPointerMove,
                onPointerUp: _handleLyricsPointerUp,
                onPointerCancel: _handleLyricsPointerCancel,
                child: Stack(
                  children: [
                    Column(
                      children: [
                        SizedBox(
                          height: _headerHeight,
                          child: _browserOpen
                              ? _BrowserHeader(
                                  controller: _searchController,
                                  focusNode: _searchFocusNode,
                                  query: _query,
                                  onClose: _closeBrowser,
                                )
                              : _ReaderHeader(
                                  song: _currentSong,
                                  onSearch: () =>
                                      _openBrowser(focusSearch: true),
                                ),
                        ),
                        Expanded(child: _buildLyricsPane(theme)),
                      ],
                    ),
                    if (_browserOpen)
                      Positioned.fill(
                        top: _headerHeight,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: _closeBrowser,
                        ),
                      ),
                    Positioned(
                      top: _headerHeight + 12,
                      right: 12,
                      bottom: 12,
                      child: IgnorePointer(
                        ignoring: !_browserOpen || !_browserPanelVisible,
                        child: ExcludeSemantics(
                          excluding: !_browserOpen || !_browserPanelVisible,
                          child: AnimatedOpacity(
                            duration: _browserRevealDuration,
                            curve: Curves.easeOut,
                            opacity: _browserPanelVisible ? 1 : 0,
                            child: _SongBrowserPanel(
                              width: browserPanelWidth,
                              songs: _filteredSongs,
                              selectedSongNumber: _currentSong.number,
                              scrollController: _browserScrollController,
                              fontSize: _displayedLyricsFontSize,
                              isInteractionEnabled: !_isPinchingLyrics,
                              onSelectSong: _selectSongByNumber,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!_browserOpen)
                      Positioned(
                        right: 16,
                        bottom: 16,
                        child: _FloatingReaderControls(
                          isDarkMode: _isDarkMode,
                          onOpenBrowser: () => _openBrowser(),
                          onThemeToggle: _toggleTheme,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildLyricsPane(ThemeData theme) {
    return DecoratedBox(
      decoration: BoxDecoration(color: theme.colorScheme.surface),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final animation = CurvedAnimation(
            parent: _lyricsSlideController,
            curve: Curves.easeOutCubic,
          );
          return ClipRect(
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                final width = constraints.maxWidth;
                final progress = animation.value;
                final currentOffset = _previousIndex == null
                    ? 0.0
                    : (1 - progress) * _slideDirection * width;
                final previousOffset = _previousIndex == null
                    ? 0.0
                    : -progress * _slideDirection * width;

                return Stack(
                  children: [
                    if (_previousIndex != null)
                      Transform.translate(
                        offset: Offset(previousOffset, 0),
                        child: _LyricsPage(
                          song: widget.songs[_previousIndex!],
                          theme: theme,
                          viewportHeight: constraints.maxHeight,
                          fontSize: _displayedLyricsFontSize,
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(currentOffset, 0),
                      child: _LyricsPage(
                        song: _currentSong,
                        theme: theme,
                        viewportHeight: constraints.maxHeight,
                        fontSize: _displayedLyricsFontSize,
                        scrollController: _lyricsScrollController,
                        isScrollEnabled: !_isPinchingLyrics,
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _handleSearchChanged() {
    final nextQuery = _searchController.text;
    setState(() {
      _query = nextQuery;
    });
    if (!_browserOpen) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_browserScrollController.hasClients) {
        return;
      }
      if (nextQuery.trim().isEmpty) {
        _syncBrowserListPosition();
        return;
      }
      _browserScrollController.jumpTo(0);
    });
  }

  void _goPrevious() {
    if (_currentIndex <= 0) {
      return;
    }
    _selectSongByIndex(_currentIndex - 1);
  }

  void _goNext() {
    if (_currentIndex >= widget.songs.length - 1) {
      return;
    }
    _selectSongByIndex(_currentIndex + 1);
  }

  void _openBrowser({bool focusSearch = false}) {
    if (_browserOpen) {
      if (focusSearch) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _browserOpen) {
            _searchFocusNode.requestFocus();
          }
        });
      }
      return;
    }
    _disarmExitPrompt();
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
    }
    _syncBrowserListPosition();
    setState(() {
      _browserOpen = true;
      _browserPanelVisible = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_browserOpen) {
        return;
      }
      _syncBrowserListPosition();
      if (focusSearch) {
        _searchFocusNode.requestFocus();
      } else {
        _searchFocusNode.unfocus();
      }
      _revealBrowserPanel();
    });
  }

  void _closeBrowser() {
    _disarmExitPrompt();
    _searchFocusNode.unfocus();
    setState(() {
      _browserOpen = false;
      _browserPanelVisible = false;
    });
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
    }
    _syncBrowserListPosition();
  }

  void _toggleTheme() {
    widget.onThemeModeChanged(_isDarkMode ? ThemeMode.light : ThemeMode.dark);
  }

  void _armExitPrompt() {
    _exitPromptTimer?.cancel();
    setState(() {
      _isExitArmed = true;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Pressione voltar novamente para sair'),
          duration: _exitPromptDuration,
        ),
      );
    _exitPromptTimer = Timer(_exitPromptDuration, () {
      if (!mounted) {
        return;
      }
      setState(() {
        _isExitArmed = false;
      });
    });
  }

  void _disarmExitPrompt() {
    _exitPromptTimer?.cancel();
    _exitPromptTimer = null;
    if (!_isExitArmed) {
      return;
    }
    setState(() {
      _isExitArmed = false;
    });
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  void _handleLyricsPointerDown(PointerDownEvent event) {
    if (!_isReaderContentPointer(event)) {
      return;
    }
    _activeLyricsPointers[event.pointer] = event.localPosition;
    if (_lyricsSlideController.isAnimating) {
      _resetSongSwipeTracking();
      return;
    }
    if (_browserOpen) {
      _resetSongSwipeTracking();
    } else if (_activeLyricsPointers.length == 1) {
      _songSwipePointer = event.pointer;
      _songSwipeStartPosition = event.localPosition;
      _songSwipeStartTime = event.timeStamp;
    } else {
      _resetSongSwipeTracking();
    }
    if (_activeLyricsPointers.length == 2) {
      _startLyricsPinch();
    }
  }

  void _handleLyricsPointerMove(PointerMoveEvent event) {
    if (!_activeLyricsPointers.containsKey(event.pointer)) {
      return;
    }
    _activeLyricsPointers[event.pointer] = event.localPosition;
    if (_activeLyricsPointers.length != 2) {
      return;
    }
    _resetSongSwipeTracking();
    if (_pinchStartDistance == null || _pinchStartFontSize == null) {
      _startLyricsPinch();
      return;
    }

    final currentDistance = _currentLyricsPointerDistance();
    if (currentDistance == null || _pinchStartDistance == 0) {
      return;
    }

    final scaledFontSize = _normalizeLyricsFontSize(
      _pinchStartFontSize! * (currentDistance / _pinchStartDistance!),
    );
    if ((_displayedLyricsFontSize - scaledFontSize).abs() < 0.1) {
      return;
    }

    setState(() {
      _displayedLyricsFontSize = scaledFontSize;
      _isPinchingLyrics = true;
    });
  }

  void _handleLyricsPointerUp(PointerUpEvent event) {
    _maybeHandleSongSwipe(event);
    _activeLyricsPointers.remove(event.pointer);
    _finishLyricsPinchIfNeeded();
    if (_songSwipePointer == event.pointer) {
      _resetSongSwipeTracking();
    }
  }

  void _handleLyricsPointerCancel(PointerCancelEvent event) {
    _activeLyricsPointers.remove(event.pointer);
    _finishLyricsPinchIfNeeded();
    if (_songSwipePointer == event.pointer) {
      _resetSongSwipeTracking();
    }
  }

  bool _isReaderContentPointer(PointerEvent event) {
    return event.localPosition.dy > _headerHeight;
  }

  void _startLyricsPinch() {
    _resetSongSwipeTracking();
    final distance = _currentLyricsPointerDistance();
    if (distance == null || distance == 0) {
      return;
    }
    setState(() {
      _pinchStartDistance = distance;
      _pinchStartFontSize = _displayedLyricsFontSize;
      _isPinchingLyrics = true;
    });
  }

  void _finishLyricsPinchIfNeeded() {
    if (_activeLyricsPointers.length >= 2) {
      _startLyricsPinch();
      return;
    }
    final shouldCommit =
        _isPinchingLyrics &&
        (_displayedLyricsFontSize - widget.lyricsFontSize).abs() >= 0.1;
    setState(() {
      _pinchStartDistance = null;
      _pinchStartFontSize = null;
      _isPinchingLyrics = false;
    });
    if (shouldCommit) {
      widget.onLyricsFontSizeChanged(_displayedLyricsFontSize);
    }
  }

  void _maybeHandleSongSwipe(PointerUpEvent event) {
    if (_browserOpen ||
        _isPinchingLyrics ||
        _lyricsSlideController.isAnimating ||
        _songSwipePointer != event.pointer ||
        _songSwipeStartPosition == null ||
        _songSwipeStartTime == null) {
      return;
    }

    final delta = event.localPosition - _songSwipeStartPosition!;
    final elapsed = event.timeStamp - _songSwipeStartTime!;
    final horizontalDistance = delta.dx.abs();
    final verticalDistance = delta.dy.abs();
    final isIntentionalHorizontalSwipe =
        elapsed <= _maxSongSwipeDuration &&
        horizontalDistance >= _songSwipeDistanceThreshold &&
        horizontalDistance > verticalDistance * _songSwipeDirectionBias;

    if (!isIntentionalHorizontalSwipe) {
      return;
    }

    if (delta.dx > 0) {
      _goPrevious();
      return;
    }
    _goNext();
  }

  void _resetSongSwipeTracking() {
    _songSwipePointer = null;
    _songSwipeStartPosition = null;
    _songSwipeStartTime = null;
  }

  double? _currentLyricsPointerDistance() {
    if (_activeLyricsPointers.length < 2) {
      return null;
    }
    final positions = _activeLyricsPointers.values.take(2).toList();
    return (positions[0] - positions[1]).distance;
  }

  double _normalizeLyricsFontSize(double fontSize) {
    final clamped = fontSize.clamp(_minLyricsFontSize, _maxLyricsFontSize);
    return (clamped * 2).roundToDouble() / 2;
  }

  void _selectSongByNumber(int number) {
    final newIndex = widget.songs.indexWhere((song) => song.number == number);
    if (newIndex == -1) {
      return;
    }
    _selectSongByIndex(newIndex);
  }

  void _selectSongByIndex(int newIndex) {
    _disarmExitPrompt();
    if (newIndex == _currentIndex) {
      if (_browserOpen) {
        _closeBrowser();
      }
      widget.onCurrentSongChanged(_currentSong.number);
      _resetLyricsScroll();
      return;
    }

    final previousIndex = _currentIndex;
    final direction = newIndex > _currentIndex ? 1 : -1;
    _lyricsSlideController.stop();
    setState(() {
      _slideDirection = direction;
      _previousIndex = previousIndex;
      _currentIndex = newIndex;
    });
    _lyricsSlideController.forward(from: 0);
    widget.onCurrentSongChanged(widget.songs[newIndex].number);
    if (_browserOpen) {
      _closeBrowser();
    } else {
      _syncBrowserListPosition();
    }
    _resetLyricsScroll();
  }

  void _resetLyricsScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_lyricsScrollController.hasClients) {
        return;
      }
      _lyricsScrollController.jumpTo(0);
    });
  }

  void _revealBrowserPanel() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_browserOpen) {
        return;
      }
      _syncBrowserListPosition();
      if (_browserPanelVisible) {
        return;
      }
      setState(() {
        _browserPanelVisible = true;
      });
    });
  }

  void _syncBrowserListPosition({
    bool animated = false,
    int remainingAttempts = 4,
  }) {
    if (_centerBrowserList(animated: animated)) {
      return;
    }
    if (remainingAttempts <= 0) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _syncBrowserListPosition(
          animated: animated,
          remainingAttempts: remainingAttempts - 1,
        );
      }
    });
  }

  bool _centerBrowserList({bool animated = true}) {
    if (!_browserScrollController.hasClients) {
      return false;
    }
    final position = _browserScrollController.position;
    if (!position.hasContentDimensions) {
      return false;
    }
    final visibleIndex = _filteredSongs.indexWhere(
      (song) => song.number == _currentSong.number,
    );
    if (visibleIndex == -1) {
      if (position.pixels > 0) {
        _browserScrollController.jumpTo(0);
      }
      return true;
    }
    final targetOffset =
        (visibleIndex * _browserRowHeight) -
        (position.viewportDimension / 2) +
        (_browserRowHeight / 2);
    final clamped = targetOffset.clamp(0.0, position.maxScrollExtent);
    if ((position.pixels - clamped).abs() < 0.5) {
      return true;
    }
    if (animated) {
      _browserScrollController.animateTo(
        clamped,
        duration: _panelDuration,
        curve: Curves.easeOutCubic,
      );
    } else {
      _browserScrollController.jumpTo(clamped);
    }
    return true;
  }
}

class _ReaderHeader extends StatelessWidget {
  const _ReaderHeader({required this.song, required this.onSearch});

  final Song song;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 2,
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Text(
                song.number.toString(),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                song.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            _HeaderActionButton(icon: Icons.search, onPressed: onSearch),
          ],
        ),
      ),
    );
  }
}

class _BrowserHeader extends StatelessWidget {
  const _BrowserHeader({
    required this.controller,
    required this.focusNode,
    required this.query,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String query;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 2,
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 10, 10),
        child: Row(
          children: [
            _HeaderActionButton(icon: Icons.arrow_back, onPressed: onClose),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Buscar por número, título ou letra',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: theme.colorScheme.primary),
                  ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                  suffixIcon: query.trim().isEmpty
                      ? null
                      : IconButton(
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          onPressed: controller.clear,
                          icon: const Icon(Icons.close, size: 18),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  const _HeaderActionButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: IconButton(
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        onPressed: onPressed,
        icon: Icon(icon, size: 22),
      ),
    );
  }
}

class _LyricsPage extends StatelessWidget {
  const _LyricsPage({
    required this.song,
    required this.theme,
    required this.viewportHeight,
    required this.fontSize,
    this.scrollController,
    this.isScrollEnabled = true,
  });

  final Song song;
  final ThemeData theme;
  final double viewportHeight;
  final double fontSize;
  final ScrollController? scrollController;
  final bool isScrollEnabled;

  @override
  Widget build(BuildContext context) {
    final content = <Widget>[];
    for (var index = 0; index < song.stanzas.length; index++) {
      if (index > 0) {
        content.add(const SizedBox(height: 24));
      }
      content.add(
        Text(
          song.stanzas[index],
          style: theme.textTheme.bodyLarge?.copyWith(
            fontSize: fontSize,
            height: 1.45,
            fontWeight: FontWeight.w400,
          ),
        ),
      );
    }

    final page = SingleChildScrollView(
      controller: scrollController,
      physics: scrollController == null || !isScrollEnabled
          ? const NeverScrollableScrollPhysics()
          : null,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.max(0, viewportHeight - 44),
        ),
        child: Align(
          alignment: Alignment.topLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: content,
          ),
        ),
      ),
    );

    if (scrollController == null) {
      return page;
    }

    return Scrollbar(controller: scrollController, child: page);
  }
}

class _FloatingReaderControls extends StatelessWidget {
  const _FloatingReaderControls({
    required this.isDarkMode,
    required this.onOpenBrowser,
    required this.onThemeToggle,
  });

  final bool isDarkMode;
  final VoidCallback onOpenBrowser;
  final VoidCallback onThemeToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton.small(
          heroTag: 'song-browser-button',
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
          onPressed: onOpenBrowser,
          child: const Icon(Icons.library_music),
        ),
        const SizedBox(height: 12),
        FloatingActionButton.small(
          heroTag: 'theme-toggle-button',
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
          onPressed: onThemeToggle,
          child: Icon(isDarkMode ? Icons.light_mode : Icons.dark_mode),
        ),
      ],
    );
  }
}

class _SongBrowserPanel extends StatelessWidget {
  const _SongBrowserPanel({
    required this.width,
    required this.songs,
    required this.selectedSongNumber,
    required this.scrollController,
    required this.fontSize,
    required this.isInteractionEnabled,
    required this.onSelectSong,
  });

  final double width;
  final List<Song> songs;
  final int selectedSongNumber;
  final ScrollController scrollController;
  final double fontSize;
  final bool isInteractionEnabled;
  final ValueChanged<int> onSelectSong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final numberStyle = theme.textTheme.titleSmall?.copyWith(
      fontSize: fontSize,
      height: 1,
      fontWeight: FontWeight.w600,
    );
    final titleStyle = theme.textTheme.bodyMedium?.copyWith(
      fontSize: fontSize,
      height: 1,
      fontWeight: FontWeight.w500,
    );
    final subtitleStyle = theme.textTheme.bodySmall?.copyWith(
      fontSize: (fontSize * 0.42).clamp(10.0, 12.0).toDouble(),
      height: 1,
    );

    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(16),
      color: theme.colorScheme.surfaceContainer,
      child: SizedBox(
        width: width,
        child: songs.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Nenhum cântico encontrado.',
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : IgnorePointer(
                ignoring: !isInteractionEnabled,
                child: Scrollbar(
                  controller: scrollController,
                  child: ListView.builder(
                    controller: scrollController,
                    physics: isInteractionEnabled
                        ? null
                        : const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    itemExtent: _browserRowHeight,
                    itemCount: songs.length,
                    itemBuilder: (context, index) {
                      final song = songs[index];
                      final subtitle = song.searchPreviewSecondaryText;
                      final isSelected = song.number == selectedSongNumber;
                      final shouldShowSubtitle =
                          subtitle != null && fontSize <= 22;
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: _browserRowSpacing,
                        ),
                        child: Material(
                          color: isSelected
                              ? theme.colorScheme.primaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => onSelectSong(song.number),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: _browserNumberWidth,
                                    child: Text(
                                      song.number.toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: numberStyle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          song.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: titleStyle,
                                        ),
                                        if (shouldShowSubtitle) ...[
                                          const SizedBox(height: 1),
                                          Text(
                                            subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: subtitleStyle,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}
