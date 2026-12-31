import 'package:material_ui/material_ui.dart';

import '../search.dart';
import '../stations.dart';
import 'artwork.dart';
import 'browse.dart';
import 'mini_player.dart';
import 'quick_scroll.dart';
import 'scope.dart';
import 'station_songs.dart';

/// One box for songs, films, singers and stations. On a tab, choosing a station
/// or film closes this with it as the result, to be shown beside the stations.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _fewFilms = 4;

  final _text = TextEditingController();
  final _scroll = ScrollController();
  Found? _found;
  bool _allFilms = false;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _search(String typed) {
    final app = Scope.of(context).app;
    setState(() {
      _allFilms = false;
      // One letter would match nearly everything.
      _found = typed.trim().length < 2 ? null : app.search.find(typed);
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _openStation(Station station) {
    FocusScope.of(context).unfocus();
    if (isTab(context)) {
      Navigator.of(context).pop(station);
    } else {
      open(context, StationScreen(station));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: TextField(
        controller: _text,
        autofocus: true,
        autocorrect: false,
        textInputAction: TextInputAction.search,
        onChanged: _search,
        decoration: const InputDecoration(
          hintText: 'Song, film or singer',
          border: InputBorder.none,
        ),
      ),
      actions: [
        if (_text.text.isNotEmpty)
          IconButton(
            tooltip: 'Clear',
            onPressed: () {
              _text.clear();
              _search('');
            },
            icon: const Icon(Icons.close),
          ),
        const SizedBox(width: 4),
      ],
    ),
    bottomNavigationBar: const MiniPlayer(),
    body: switch (_found) {
      null => const SizedBox.shrink(),
      final found => _results(context, found),
    },
  );

  Widget _results(BuildContext context, Found found) {
    final Scope(:app, :player) = Scope.of(context);
    final films = _allFilms ? found.films : found.films.take(_fewFilms);
    final more = found.films.length - films.length;

    if (found.stations.isEmpty && films.isEmpty && found.songs.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Nothing found. Try fewer letters.'),
        ),
      );
    }

    Widget stationItem(Station s) => BrowseItem(
      art: s.isMovie ? const RecordArt() : IconArt(stationIcon(s)),
      title: s.name,
      subtitle: songCount(s.songs.length),
      onTap: () => _openStation(s),
    );

    Widget songItem(Song song) => ValueListenableBuilder(
      valueListenable: player.current,
      builder: (context, current, _) => BrowseItem(
        art: const RecordArt(),
        title: song.title,
        subtitle: song.about,
        marked: current == song,
        onTap: () {
          FocusScope.of(context).unfocus();
          ScaffoldMessenger.of(context).removeCurrentSnackBar();
          current == song
              ? player.toggle()
              : player.playStation(app.stationOf(song), first: song);
        },
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final columns = browseColumns(
          context,
          box.maxWidth - browseEdge - QuickScroll.strip,
        );
        List<Widget> section(String name, Iterable<Station> found) => [
          SliverToBoxAdapter(child: BrowseHeading(name)),
          SliverPadding(
            // Kept clear for the scrollbar, as in the other lists.
            padding: const EdgeInsets.only(
              left: browseEdge,
              right: QuickScroll.strip,
            ),
            sliver: SliverGrid(
              gridDelegate: columns,
              delegate: SliverChildListDelegate([
                for (final s in found) stationItem(s),
              ]),
            ),
          ),
        ];
        return Scrollbar(
          controller: _scroll,
          child: CustomScrollView(
            controller: _scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (found.stations.isNotEmpty)
                ...section('Stations', found.stations),
              if (films.isNotEmpty) ...section('Movies', films),
              if (more > 0)
                SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => _allFilms = true),
                      child: Text('Show $more more'),
                    ),
                  ),
                ),
              if (found.songs.isNotEmpty) ...[
                const SliverToBoxAdapter(child: BrowseHeading('Songs')),
                SliverPadding(
                  padding: const EdgeInsets.only(
                    left: browseEdge,
                    right: QuickScroll.strip,
                    bottom: 20,
                  ),
                  sliver: SliverGrid.builder(
                    gridDelegate: columns,
                    itemCount: found.songs.length,
                    itemBuilder: (_, i) => songItem(found.songs[i]),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
