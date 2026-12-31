import 'dart:math';

import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';

import '../stations.dart';
import 'artwork.dart';
import 'mini_player.dart';
import 'scope.dart';
import 'settings_screen.dart';
import 'station_songs.dart';

/// Every station under its group. Tapping one plays it and opens its songs:
/// beside the stations on a tab, on a screen of its own on a phone.
class StationsScreen extends StatefulWidget {
  const StationsScreen({super.key});

  @override
  State<StationsScreen> createState() => _StationsScreenState();
}

class _StationsScreenState extends State<StationsScreen> {
  /// The station shown on a tab, if one was tapped.
  Station? _chosen;

  void _tap(Station station, {required bool wide}) {
    final player = Scope.of(context).player;
    // Looking at the station that is already on must not restart it.
    if (player.station.value != station) {
      player.playStation(station);
    } else if (!player.output.playing.value) {
      player.toggle();
    }
    setState(() => _chosen = station);
    if (!wide) open(context, StationScreen(station));
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Maifil'),
        actions: [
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
            child: ValueListenableBuilder(
              valueListenable: scope.player.station,
              builder: (context, playing, _) {
                if (!wide) {
                  return _StationTiles(
                    marked: playing,
                    onTap: (s) => _tap(s, wide: false),
                  );
                }
                final shown = _chosen ?? playing ?? scope.app.stations.first;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 380,
                      child: _StationTiles(
                        marked: shown,
                        onTap: (s) => _tap(s, wide: true),
                      ),
                    ),
                    Expanded(
                      child: StationSongs(
                        shown,
                        key: ValueKey(shown.name),
                        heading: true,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Map<String, List<Station>> _grouped(List<Station> stations) {
  final groups = <String, List<Station>>{};
  for (final s in stations) {
    (groups[s.group] ??= []).add(s);
  }
  return groups;
}

class _StationTiles extends StatelessWidget {
  const _StationTiles({required this.marked, required this.onTap});

  final Station? marked;
  final ValueChanged<Station> onTap;

  @override
  Widget build(BuildContext context) {
    final groups = _grouped(Scope.of(context).app.stations);
    return LayoutBuilder(
      builder: (context, box) {
        final columns = max(2, (box.maxWidth - 32) ~/ 170);
        return ListView(
          primary: false,
          padding: const EdgeInsets.fromLTRB(11, 0, 11, 24),
          children: [
            for (final MapEntry(key: group, value: stations)
                in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 16, 9, 6),
                child: Text(
                  group,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              // A short last row is stretched, so no group ends in a gap.
              for (final row in stations.slices(columns))
                Row(
                  children: [
                    for (final s in row)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: _Tile(
                            station: s,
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
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.station,
    required this.marked,
    required this.onTap,
  });

  final Station station;
  final bool marked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = marked ? colors.onSecondaryContainer : colors.onSurface;
    return Material(
      color: marked ? colors.secondaryContainer : colors.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 72 + MediaQuery.textScalerOf(context).scale(40),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox.square(
                    dimension: 40,
                    child: Artwork.station(station),
                  ),
                  const Spacer(),
                  Text(
                    '${station.songs.length}',
                    semanticsLabel: songCount(station.songs.length),
                    style: TextStyle(
                      fontSize: 13,
                      color: marked ? ink : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    station.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w500,
                      color: ink,
                    ),
                  ),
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
