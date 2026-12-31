import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/catalogue.dart';
import '../core/queries.dart';
import 'mini_player.dart';
import 'quick_scroll.dart';
import 'scope.dart';
import 'song_list_screen.dart';

/// Singers, music directors or films, with their number of songs.
class NamesScreen extends StatefulWidget {
  const NamesScreen({
    super.key,
    required this.library,
    required this.title,
    required this.kind,
    required this.lang,
  });

  final MusicLibrary library;
  final String title;
  final NameKind kind;
  final String lang;

  @override
  State<NamesScreen> createState() => _NamesScreenState();
}

class _NamesScreenState extends State<NamesScreen> {
  bool _alphabetical = false;
  (int, bool)? _shown;
  List<(String, int)> _names = const [];

  void _refresh() {
    final want = (widget.library.revision, _alphabetical);
    if (_shown == want) return;
    _shown = want;
    _names = namesIn(
      songsIn(widget.library.songs, widget.lang, SongKind.song),
      widget.kind,
      alphabetical: _alphabetical,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        PopupMenuButton<bool>(
          tooltip: 'Order',
          icon: const Icon(Icons.sort),
          initialValue: _alphabetical,
          onSelected: (v) => setState(() => _alphabetical = v),
          itemBuilder: (_) => const [
            PopupMenuItem(value: false, child: Text('Most songs first')),
            PopupMenuItem(value: true, child: Text('A to Z')),
          ],
        ),
      ],
    ),
    bottomNavigationBar: const MiniPlayer(),
    body: ListenableBuilder(
      listenable: Scope.of(context).app,
      builder: (context, _) {
        _refresh();
        return ColoredBox(
          color: Theme.of(context).colorScheme.surface,
          child: QuickScrollList(
            // A new order starts from the top.
            key: ValueKey(_alphabetical),
            itemCount: _names.length,
            itemHeight: 56,
            itemBuilder: (context, i) {
              final (name, count) = _names[i];
              return Material(
                type: MaterialType.transparency,
                child: ListTile(
                  title: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text('$count'),
                  onTap: () => openName(
                    context,
                    widget.library,
                    widget.kind,
                    name,
                    widget.lang,
                  ),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

/// All songs in one language by a person or from a film.
void openName(
  BuildContext context,
  MusicLibrary library,
  NameKind kind,
  String name,
  String? lang,
) => open(
  context,
  SongListScreen(
    library: library,
    title: name,
    query: () => songsBy(
      sungSongs(library.songs).where((s) => s.details.lang == lang),
      kind,
      name,
    ),
  ),
);
