import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/library.dart';
import '../core/queries.dart';
import 'mini_player.dart';
import 'quick_scroll.dart';
import 'scope.dart';
import 'search_screen.dart';
import 'song_row.dart';

typedef SongQuery = List<Song> Function();

class SongListScreen extends StatefulWidget {
  const SongListScreen({
    super.key,
    required this.library,
    required this.title,
    required this.query,
    this.keepOrder = false,
    this.sorting = false,
  });

  final MusicLibrary library;
  final String title;

  /// Run again whenever the library changes.
  final SongQuery query;

  /// For lists with an order of their own, such as Geet Ramayan.
  final bool keepOrder;

  /// The To sort list, where tapping a song's button edits it.
  final bool sorting;

  @override
  State<SongListScreen> createState() => _SongListScreenState();
}

class _SongListScreenState extends State<SongListScreen> {
  late SongSort? _sort = widget.keepOrder ? null : SongSort.title;
  List<Song> _songs = const [];
  Object? _shown;

  void _refresh() {
    final found = widget.query();
    // Sorting thousands of songs on every notification would be wasteful.
    final want = (widget.library.revision, _sort, found.length);
    if (_shown == want) return;
    _shown = want;
    _songs = _sort == null ? found : sortSongs(found, _sort!);
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Search',
            onPressed: () => open(context, SearchScreen(widget.library)),
            icon: const Icon(Icons.search),
          ),
          if (!widget.keepOrder)
            PopupMenuButton<SongSort>(
              tooltip: 'Sort by',
              icon: const Icon(Icons.sort),
              initialValue: _sort,
              onSelected: (v) => setState(() => _sort = v),
              itemBuilder: (_) => const [
                PopupMenuItem(value: SongSort.title, child: Text('Song name')),
                PopupMenuItem(value: SongSort.film, child: Text('Film')),
                PopupMenuItem(value: SongSort.singer, child: Text('Singer')),
                PopupMenuItem(
                  value: SongSort.music,
                  child: Text('Music director'),
                ),
              ],
            ),
        ],
      ),
      bottomNavigationBar: const MiniPlayer(),
      body: ListenableBuilder(
        listenable: scope.app,
        builder: (context, _) {
          _refresh();
          if (_songs.isEmpty) {
            return const Center(child: Text('No songs here yet.'));
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: () => scope.player.playList(
                        _songs,
                        first: _songs.first,
                        shuffled: false,
                      ),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Play'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          scope.player.playList(_songs, shuffled: true),
                      icon: const Icon(Icons.shuffle),
                      label: const Text('Shuffle'),
                    ),
                    Text(songCount(_songs.length)),
                  ],
                ),
              ),
              Expanded(
                child: SongRows(
                  key: ValueKey(_sort),
                  library: widget.library,
                  songs: _songs,
                  sorting: widget.sorting,
                  showMusic: _sort == SongSort.music,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Song rows with a scrollbar. Tapping one plays the list from there.
class SongRows extends StatelessWidget {
  const SongRows({
    super.key,
    required this.library,
    required this.songs,
    this.sorting = false,
    this.showMusic = false,
  });

  final MusicLibrary library;
  final List<Song> songs;
  final bool sorting;
  final bool showMusic;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surface,
    child: QuickScrollList(
      itemCount: songs.length,
      itemHeight: 64,
      itemBuilder: (context, i) => SongRow(
        library: library,
        song: songs[i],
        sorting: sorting,
        showMusic: showMusic,
        onPlay: () => Scope.of(context).player.playList(songs, first: songs[i]),
      ),
    ),
  );
}
