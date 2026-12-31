import 'package:material_ui/material_ui.dart';

import '../stations.dart';
import 'artwork.dart';
import 'mini_player.dart';
import 'quick_scroll.dart';
import 'scope.dart';

/// One station on a phone.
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

/// A station's songs as tiles.
class StationSongs extends StatefulWidget {
  const StationSongs(this.station, {super.key, this.heading = false});

  final Station station;

  /// Shows the station's name, for when no app bar does.
  final bool heading;

  @override
  State<StationSongs> createState() => _StationSongsState();
}

class _StationSongsState extends State<StationSongs> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = Scope.of(context).player;
    final station = widget.station;
    return ValueListenableBuilder(
      valueListenable: player.alphabetical,
      builder: (context, wanted, _) {
        final alphabetical = wanted && station.canSort;
        final songs = station.inOrder(alphabetical: alphabetical);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.heading)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Text(
                  station.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () =>
                              player.playStation(station, shuffled: false),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Play'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              player.playStation(station, shuffled: true),
                          icon: const Icon(Icons.shuffle),
                          label: const Text('Shuffle'),
                        ),
                      ],
                    ),
                  ),
                  if (station.canSort)
                    PopupMenuButton<bool>(
                      tooltip: 'Order',
                      icon: const Icon(Icons.sort),
                      initialValue: alphabetical,
                      onSelected: (v) {
                        player.setAlphabetical(v);
                        if (_scroll.hasClients) _scroll.jumpTo(0);
                      },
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
              child: QuickScroll(
                controller: _scroll,
                labelAt: (fraction) {
                  final i = (fraction * (songs.length - 1)).round();
                  return alphabetical
                      ? songs[i].title[0].toUpperCase()
                      : '${i + 1}';
                },
                child: GridView.builder(
                  controller: _scroll,
                  // The right side keeps clear of the scrollbar.
                  padding: const EdgeInsets.fromLTRB(16, 4, 24, 16),
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 200,
                    mainAxisExtent:
                        120 + MediaQuery.textScalerOf(context).scale(60),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: songs.length,
                  itemBuilder: (_, i) => _SongTile(station, songs[i]),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SongTile extends StatelessWidget {
  const _SongTile(this.station, this.song);

  final Station station;
  final Song song;

  @override
  Widget build(BuildContext context) {
    final player = Scope.of(context).player;
    final colors = Theme.of(context).colorScheme;
    final about = song.film ?? song.singers.join(', ');
    return ListenableBuilder(
      listenable: Listenable.merge([player.current, player.station]),
      builder: (context, _) {
        final playing =
            player.current.value == song && player.station.value == station;
        final ink = playing ? colors.onSecondaryContainer : colors.onSurface;
        return Material(
          color: playing ? colors.secondaryContainer : colors.surface,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: playing
                ? player.toggle
                : () => player.playStation(station, first: song),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 104, child: Artwork.song(song, radius: 0)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 7, 10, 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.25,
                            fontWeight: FontWeight.w500,
                            color: ink,
                          ),
                        ),
                        if (about.isNotEmpty)
                          Text(
                            about,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: playing ? ink : colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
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
