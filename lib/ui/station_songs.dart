import 'package:material_ui/material_ui.dart';

import '../player.dart';
import '../stations.dart';
import 'artwork.dart';
import 'browse.dart';
import 'mini_player.dart';
import 'scope.dart';

/// One station or film on a phone.
class StationScreen extends StatelessWidget {
  const StationScreen(this.station, {super.key});

  final Station station;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(station.name)),
    bottomNavigationBar: const MiniPlayer(),
    body: StationSongs(station),
  );
}

/// The songs of a station or film.
class StationSongs extends StatelessWidget {
  const StationSongs(
    this.station, {
    super.key,
    this.heading = false,
    this.onBack,
  });

  final Station station;

  /// Shows the station's name, for when no app bar does.
  final bool heading;

  /// Adds a back button to the heading.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final player = Scope.of(context).player;
    return ValueListenableBuilder(
      valueListenable: player.alphabetical,
      builder: (context, wanted, _) {
        final alphabetical = wanted && station.canSort;
        final songs = station.inOrder(alphabetical: alphabetical);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (heading) PaneHeading(station.name, onBack: onBack),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => player.playStation(station),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Play'),
                        ),
                        _ShuffleSwitch(player),
                      ],
                    ),
                  ),
                  if (station.canSort)
                    PopupMenuButton<bool>(
                      tooltip: 'Order',
                      icon: const Icon(Icons.sort),
                      initialValue: alphabetical,
                      onSelected: player.setAlphabetical,
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: true, child: Text('A to Z')),
                        PopupMenuItem(
                          value: false,
                          child: Text('Songlist order'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Expanded(
              child: BrowseList(
                storageId:
                    'songs/${station.group}/${station.name}/$alphabetical',
                count: songs.length,
                labelAt: (i) =>
                    alphabetical ? songs[i].title[0].toUpperCase() : '${i + 1}',
                itemBuilder: (context, i) {
                  final song = songs[i];
                  final singers = song.singers.join(', ');
                  return ListenableBuilder(
                    listenable: Listenable.merge([
                      player.current,
                      player.station,
                    ]),
                    builder: (context, _) {
                      final playing =
                          player.current.value == song &&
                          player.station.value == station;
                      return BrowseItem(
                        art: const RecordArt(),
                        title: song.title,
                        // Repeating the film on each of its songs says nothing.
                        subtitle: station.isMovie
                            ? singers
                            : song.film ?? singers,
                        marked: playing,
                        onTap: playing
                            ? player.toggle
                            : () => player.playStation(station, first: song),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Turns shuffle on or off without starting anything. It is the same setting as
/// in Now playing.
class _ShuffleSwitch extends StatelessWidget {
  const _ShuffleSwitch(this.player);

  final Player player;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ValueListenableBuilder(
      valueListenable: player.shuffle,
      builder: (context, on, _) => Semantics(
        toggled: on,
        child: OutlinedButton.icon(
          onPressed: player.toggleShuffle,
          style: OutlinedButton.styleFrom(
            backgroundColor: on ? colors.secondaryContainer : null,
            foregroundColor: on
                ? colors.onSecondaryContainer
                : colors.onSurfaceVariant,
          ),
          icon: const Icon(Icons.shuffle),
          label: Text(on ? 'Shuffle on' : 'Shuffle off'),
        ),
      ),
    );
  }
}

/// The title above the right-hand side on a tab.
class PaneHeading extends StatelessWidget {
  const PaneHeading(
    this.title, {
    super.key,
    this.onBack,
    this.actions = const [],
  });

  final String title;
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(onBack == null ? 16 : 4, 8, 4, 8),
    child: Row(
      children: [
        if (onBack != null) BackButton(onPressed: onBack),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        ...actions,
      ],
    ),
  );
}
