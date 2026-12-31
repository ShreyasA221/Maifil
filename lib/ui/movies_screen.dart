import 'package:material_ui/material_ui.dart';

import '../stations.dart';
import 'artwork.dart';
import 'browse.dart';
import 'mini_player.dart';
import 'scope.dart';
import 'station_songs.dart';

/// Every film, on a phone.
class MoviesScreen extends StatelessWidget {
  const MoviesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Movies'),
      actions: const [ViewButton(), MovieOrderButton()],
    ),
    bottomNavigationBar: const MiniPlayer(),
    body: Movies(
      onTap: (movie) {
        startStation(context, movie);
        open(context, StationScreen(movie));
      },
    ),
  );
}

class MovieOrderButton extends StatelessWidget {
  const MovieOrderButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => PopupMenuButton<bool>(
        tooltip: 'Order',
        icon: const Icon(Icons.sort),
        initialValue: app.fullestMoviesFirst,
        onSelected: app.setFullestMoviesFirst,
        itemBuilder: (_) => const [
          PopupMenuItem(value: false, child: Text('A to Z')),
          PopupMenuItem(value: true, child: Text('Most songs first')),
        ],
      ),
    );
  }
}

class Movies extends StatelessWidget {
  const Movies({super.key, required this.onTap});

  final ValueChanged<Station> onTap;

  @override
  Widget build(BuildContext context) {
    final Scope(:app, :player) = Scope.of(context);
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final fullest = app.fullestMoviesFirst;
        final movies = [...app.movies];
        if (fullest) {
          movies.sort((a, b) {
            final byCount = b.songs.length - a.songs.length;
            return byCount != 0
                ? byCount
                : a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        }
        return BrowseGrid(
          storageId: 'movies/$fullest',
          count: movies.length,
          labelAt: (i) => fullest
              ? songCount(movies[i].songs.length)
              : movies[i].name[0].toUpperCase(),
          itemBuilder: (context, i, view) => ValueListenableBuilder(
            valueListenable: player.station,
            builder: (context, playing, _) => BrowseTile(
              view: view,
              art: (radius) => RecordArt(radius: radius),
              title: movies[i].name,
              subtitle: songCount(movies[i].songs.length),
              marked: movies[i] == playing,
              onTap: () => onTap(movies[i]),
            ),
          ),
        );
      },
    );
  }
}
