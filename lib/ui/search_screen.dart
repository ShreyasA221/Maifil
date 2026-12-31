import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/library.dart';
import '../core/queries.dart';
import 'mini_player.dart';
import 'scope.dart';
import 'song_list_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen(this.library, {super.key});

  final MusicLibrary library;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _text = TextEditingController();
  List<Song> _found = const [];
  Object? _shown;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _refresh() {
    final want = (widget.library.revision, _text.text);
    if (_shown == want) return;
    _shown = want;
    _found = searchSongs(widget.library.songs, _text.text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: TextField(
        controller: _text,
        autofocus: true,
        textInputAction: TextInputAction.search,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          hintText: 'Song, film, singer or music director',
          border: InputBorder.none,
        ),
      ),
      actions: [
        if (_text.text.isNotEmpty)
          IconButton(
            tooltip: 'Clear',
            onPressed: () => setState(_text.clear),
            icon: const Icon(Icons.close),
          ),
      ],
    ),
    bottomNavigationBar: const MiniPlayer(),
    body: ListenableBuilder(
      listenable: Scope.of(context).app,
      builder: (context, _) {
        _refresh();
        if (_text.text.trim().isEmpty) {
          return Center(child: Text('Search in ${widget.library.name}'));
        }
        if (_found.isEmpty) {
          return const Center(child: Text('No match. Try fewer words.'));
        }
        return SongRows(
          key: ValueKey(_text.text),
          library: widget.library,
          songs: _found,
        );
      },
    ),
  );
}
