import 'package:material_ui/material_ui.dart';

import '../stations.dart';
import 'artwork.dart';
import 'browse.dart';
import 'logo.dart';
import 'mini_player.dart';
import 'movies_screen.dart';
import 'scope.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'station_songs.dart';

/// Every station under its group, with Movies first under More. Tapping a station opens its
/// songs without playing: beside the stations on a tab, on a screen of its own
/// on a phone.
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
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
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
              title: const AppName(logoSize: 30),
              actions: [
                IconButton(
                  tooltip: 'Search',
                  onPressed: _search,
                  icon: const Icon(Icons.search),
                ),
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
                            VerticalDivider(
                              width: 17,
                              thickness: 1,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant
                                  .withValues(alpha: 0.35),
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

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    final groups = <String, List<Station>>{};
    for (final s in app.stations) {
      (groups[s.group] ??= []).add(s);
    }
    final columns = browseColumns(context);
    Widget section(List<Widget> children) => SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: browseEdge),
      sliver: SliverGrid(
        gridDelegate: columns,
        delegate: SliverChildListDelegate(children),
      ),
    );

    return CustomScrollView(
      primary: false,
      slivers: [
        const SliverPadding(padding: EdgeInsets.only(top: 4)),
        for (final MapEntry(key: group, value: stations) in groups.entries) ...[
          SliverToBoxAdapter(child: BrowseHeading(group)),
          section([
            if (group == 'More')
              BrowseItem(
                art: const IconArt(Icons.movie_outlined),
                title: 'Movies',
                subtitle: '${app.movies.length} films',
                marked: moviesMarked,
                onTap: onMovies,
              ),
            for (final s in stations)
              BrowseItem(
                art: IconArt(stationIcon(s)),
                title: s.name,
                subtitle: songCount(s.songs.length),
                marked: s == marked,
                onTap: () => onTap(s),
              ),
          ]),
        ],
        const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
      ],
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
