import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../stations.dart';
import 'artwork.dart';
import 'browse.dart';
import 'mini_player.dart';
import 'movies_screen.dart';
import 'scope.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'station_songs.dart';

/// Movies, then every station under its group. Tapping a station plays it and
/// opens its songs: beside the stations on a tab, on a screen of its own on a
/// phone.
class StationsScreen extends StatefulWidget {
  const StationsScreen({super.key});

  @override
  State<StationsScreen> createState() => _StationsScreenState();
}

class _StationsScreenState extends State<StationsScreen> {
  /// What the right-hand side of a tab shows: a station or film, or all films.
  Station? _chosen;
  bool _movies = false;

  void _tap(Station station, {required bool wide}) {
    startStation(context, station);
    setState(() {
      _chosen = station;
      _movies = false;
    });
    if (!wide) open(context, StationScreen(station));
  }

  void _openMovies({required bool wide}) {
    setState(() => _movies = true);
    if (!wide) open(context, const MoviesScreen());
  }

  Future<void> _search() async {
    final chosen = await Navigator.of(context)
        .push(MaterialPageRoute<Station>(builder: (_) => const SearchScreen()));
    if (chosen != null && mounted) _tap(chosen, wide: isTab(context));
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final wide = isTab(context);
    return ValueListenableBuilder(
      valueListenable: scope.player.station,
      builder: (context, playing, _) {
        final shown = _chosen ?? playing ?? scope.app.stations.first;
        final inFilm = wide && !_movies && shown.isMovie;
        return PopScope(
          // On a tab, back goes from a film to all films before leaving.
          canPop: !inFilm,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) _openMovies(wide: true);
          },
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Maifil'),
              actions: [
                IconButton(
                  tooltip: 'Search',
                  onPressed: _search,
                  icon: const Icon(Icons.search),
                ),
                const ViewButton(),
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () => open(context, const SettingsScreen()),
                  icon: const Icon(Icons.settings_outlined),
                ),
                const SizedBox(width: 4),
              ],
            ),
            bottomNavigationBar: const MiniPlayer(),
            body: Column(
              children: [
                const _FolderNotice(),
                Expanded(
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              width: 400,
                              child: _Stations(
                                marked: _movies ? null : shown,
                                moviesMarked: _movies || shown.isMovie,
                                onMovies: () => _openMovies(wide: true),
                                onTap: (s) => _tap(s, wide: true),
                              ),
                            ),
                            Expanded(
                              child: _movies
                                  ? _MoviesPane(
                                      onTap: (s) => _tap(s, wide: true),
                                    )
                                  : StationSongs(
                                      shown,
                                      key: ObjectKey(shown),
                                      heading: true,
                                      onBack: inFilm
                                          ? () => _openMovies(wide: true)
                                          : null,
                                    ),
                            ),
                          ],
                        )
                      : _Stations(
                          marked: playing,
                          moviesMarked: playing?.isMovie ?? false,
                          onMovies: () => _openMovies(wide: false),
                          onTap: (s) => _tap(s, wide: false),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MoviesPane extends StatelessWidget {
  const _MoviesPane({required this.onTap});

  final ValueChanged<Station> onTap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const PaneHeading('Movies', actions: [MovieOrderButton()]),
      Expanded(child: Movies(onTap: onTap)),
    ],
  );
}

class _Stations extends StatelessWidget {
  const _Stations({
    required this.marked,
    required this.moviesMarked,
    required this.onMovies,
    required this.onTap,
  });

  final Station? marked;
  final bool moviesMarked;
  final VoidCallback onMovies;
  final ValueChanged<Station> onTap;

  /// Spreads tiles so that rows differ by at most one, and no group ends in a
  /// gap.
  static Iterable<List<Station>> _rows(List<Station> all, int columns) sync* {
    final rows = (all.length / columns).ceil();
    var at = 0;
    for (var row = 0; row < rows; row++) {
      final size = ((all.length - at) / (rows - row)).ceil();
      yield all.sublist(at, at += size);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    final groups = <String, List<Station>>{};
    for (final s in app.stations) {
      (groups[s.group] ??= []).add(s);
    }
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          final view = app.view;
          final columns = columnsFor(view, box.maxWidth - 32);
          final gap = switch (view) {
            BrowseView.big => 7.0,
            BrowseView.small => 4.0,
            BrowseView.list => 3.0,
          };
          return ListView(
            primary: false,
            padding: EdgeInsets.fromLTRB(16 - gap, 4, 16 - gap, 24),
            children: [
              Padding(
                padding: EdgeInsets.all(gap),
                child: _StationTile(
                  view: view,
                  icon: Icons.movie_outlined,
                  name: 'Movies',
                  count: app.movies.length,
                  marked: moviesMarked,
                  onTap: onMovies,
                ),
              ),
              for (final MapEntry(key: group, value: stations)
                  in groups.entries) ...[
                Padding(
                  padding: EdgeInsets.fromLTRB(gap + 4, 18, gap, 8),
                  child: Text(
                    group,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final row in _rows(stations, columns))
                  Row(
                    children: [
                      for (final s in row)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.all(gap),
                            child: _StationTile(
                              view: view,
                              icon: stationIcon(s),
                              name: s.name,
                              count: s.songs.length,
                              marked: s == marked,
                              onTap: () => onTap(s),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _StationTile extends StatelessWidget {
  const _StationTile({
    required this.view,
    required this.icon,
    required this.name,
    required this.count,
    required this.marked,
    required this.onTap,
  });

  final BrowseView view;
  final IconData icon;
  final String name;
  final int count;
  final bool marked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final ink = marked ? colors.onSecondaryContainer : colors.onSurface;
    final faint = marked ? ink : colors.onSurfaceVariant;
    final big = view == BrowseView.big;
    final list = view == BrowseView.list;

    final picture = Icon(icon, size: big ? 32 : 22, color: faint);
    final number = Text(
      '$count',
      style: TextStyle(fontSize: big ? 14 : 12, color: faint),
    );
    final label = Text(
      name,
      maxLines: list ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: view == BrowseView.small ? 13 : 16,
        height: 1.25,
        fontWeight: FontWeight.w500,
        color: ink,
      ),
    );

    return Material(
      color: marked ? colors.secondaryContainer : colors.surface,
      borderRadius: BorderRadius.circular(big ? 18 : 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: switch (view) {
            BrowseView.big => 84 + scaler.scale(42),
            BrowseView.small => 52 + scaler.scale(34),
            BrowseView.list => 28 + scaler.scale(24),
          },
          padding: EdgeInsets.all(
            big
                ? 16
                : list
                ? 12
                : 10,
          ),
          child: list
              ? Row(
                  children: [
                    picture,
                    const SizedBox(width: 14),
                    Expanded(child: label),
                    const SizedBox(width: 8),
                    number,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        picture,
                        const SizedBox(width: 4),
                        // Shrinks rather than overflows with very large text.
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: number,
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: label,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Appears only while the song folder cannot be read.
class _FolderNotice extends StatelessWidget {
  const _FolderNotice();

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => app.reachable
          ? const SizedBox.shrink()
          : MaterialBanner(
              leading: const Icon(Icons.sd_card_alert_outlined),
              content: const Text(
                'The song folder cannot be opened. If it is on an SD card, check that the card is in.',
              ),
              actions: [
                TextButton(
                  onPressed: app.check,
                  child: const Text('Try again'),
                ),
                TextButton(
                  onPressed: () => chooseFolder(context),
                  child: const Text('Change song folder'),
                ),
              ],
            ),
    );
  }
}
