import 'package:material_ui/material_ui.dart';

import '../player.dart';
import '../stations.dart';
import 'artwork.dart';
import 'play_icon.dart';
import 'scope.dart';
import 'station_songs.dart';
import 'swipe_controls.dart';

class NowPlayingScreen extends StatelessWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Scope(:app, :player) = Scope.of(context);
    final theme = Theme.of(context);
    return ValueListenableBuilder(
      valueListenable: player.current,
      builder: (context, song, _) {
        if (song == null) return const Scaffold();
        return Scaffold(
          appBar: AppBar(title: Text(player.station.value?.name ?? '')),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  children: [
                    // Takes whatever height the rest leaves.
                    Expanded(
                      child: SwipeControls(
                        child: Column(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  8,
                                  24,
                                  20,
                                ),
                                child: Center(
                                  child: AspectRatio(
                                    aspectRatio: 1,
                                    child: CoverArt(song, radius: 20),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                              child: Column(
                                children: [
                                  Text(
                                    song.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                  if (song.film case final film?)
                                    _Film(film, movie: app.movieOf(song)),
                                  if (song.singers.isNotEmpty)
                                    Text(
                                      song.singers.join(', '),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _SeekBar(player.output),
                    _Buttons(player),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The film or album. A film opens all of its songs, without changing what is
/// playing.
class _Film extends StatelessWidget {
  const _Film(this.name, {required this.movie});

  final String name;
  final Station? movie;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final movie = this.movie;
    final text = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: movie == null
              ? theme.colorScheme.onSurfaceVariant
              : theme.colorScheme.primary,
        ),
      ),
    );
    if (movie == null) return text;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => open(context, StationScreen(movie)),
      child: text,
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar(this.output);

  final AudioOutput output;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  /// Where the thumb is while being dragged.
  double? _drag;

  static String _time(double ms) {
    final s = ms ~/ 1000;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.output.position,
      widget.output.length,
    ]),
    builder: (context, _) {
      final length = widget.output.length.value.inMilliseconds.toDouble();
      final at =
          (_drag ?? widget.output.position.value.inMilliseconds.toDouble())
              .clamp(0.0, length);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          children: [
            Slider(
              max: length == 0 ? 1 : length,
              value: at,
              onChanged: length == 0 ? null : (v) => setState(() => _drag = v),
              onChangeEnd: (v) async {
                await widget.output.seek(Duration(milliseconds: v.round()));
                if (mounted) setState(() => _drag = null);
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text(_time(at)), Text(_time(length))],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _Buttons extends StatelessWidget {
  const _Buttons(this.player);

  final Player player;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([
        player.shuffle,
        player.repeat,
        player.output.playing,
      ]),
      builder: (context, _) {
        final shuffle = player.shuffle.value;
        final repeat = player.repeat.value;
        final playing = player.output.playing.value;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              tooltip: shuffle ? 'Shuffle on' : 'Shuffle off',
              color: shuffle ? colors.primary : colors.onSurfaceVariant,
              onPressed: player.toggleShuffle,
              icon: const Icon(Icons.shuffle),
            ),
            IconButton(
              tooltip: 'Previous',
              iconSize: 36,
              onPressed: player.previous,
              icon: const Icon(Icons.skip_previous),
            ),
            IconButton.filled(
              tooltip: playing ? 'Pause' : 'Play',
              iconSize: 44,
              onPressed: player.toggle,
              icon: PlayIcon(player),
            ),
            IconButton(
              tooltip: 'Next',
              iconSize: 36,
              onPressed: player.next,
              icon: const Icon(Icons.skip_next),
            ),
            IconButton(
              tooltip: switch (repeat) {
                QueueRepeat.off => 'Repeat off',
                QueueRepeat.all => 'Repeating the list',
                QueueRepeat.one => 'Repeating this song',
              },
              color: repeat == QueueRepeat.off
                  ? colors.onSurfaceVariant
                  : colors.primary,
              onPressed: player.cycleRepeat,
              icon: Icon(
                repeat == QueueRepeat.one ? Icons.repeat_one : Icons.repeat,
              ),
            ),
          ],
        );
      },
    );
  }
}
