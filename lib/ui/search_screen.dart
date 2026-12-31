import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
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
      startStation(context, station);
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
    final colors = Theme.of(context).colorScheme;
    final films = _allFilms ? found.films : found.films.take(_fewFilms);
    final more = found.films.length - films.length;

    Widget stationRow(Station s) => _Row(
      art: (radius) => s.isMovie
          ? RecordArt(radius: radius)
          : Icon(stationIcon(s), color: colors.onSurfaceVariant),
      title: s.name,
      subtitle: songCount(s.songs.length),
      onTap: () => _openStation(s),
    );

    final top = [
      if (found.stations.isNotEmpty) const _Heading('Stations'),
      for (final s in found.stations) stationRow(s),
      if (films.isNotEmpty) const _Heading('Movies'),
      for (final m in films) stationRow(m),
      if (more > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _allFilms = true),
            child: Text('Show $more more'),
          ),
        ),
      if (found.songs.isNotEmpty) const _Heading('Songs'),
    ];
    if (top.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Nothing found. Try fewer letters.'),
        ),
      );
    }
    return Scrollbar(
      controller: _scroll,
      child: ListView.builder(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        // Kept clear for the scrollbar, as in the other lists.
        padding: const EdgeInsets.only(right: QuickScroll.strip, bottom: 20),
        itemCount: top.length + found.songs.length,
        itemBuilder: (context, i) {
          if (i < top.length) return top[i];
          final song = found.songs[i - top.length];
          return ValueListenableBuilder(
            valueListenable: player.current,
            builder: (context, current, _) => _Row(
              art: (radius) => RecordArt(radius: radius),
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
        },
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.art,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.marked = false,
  });

  final Widget Function(double radius) art;
  final String title;
  final String subtitle;
  final bool marked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 24 + MediaQuery.textScalerOf(context).scale(44),
    child: BrowseTile(
      view: BrowseView.list,
      art: art,
      title: title,
      subtitle: subtitle,
      marked: marked,
      onTap: onTap,
    ),
  );
}
