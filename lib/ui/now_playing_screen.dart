import 'package:material_ui/material_ui.dart';

import '../player.dart';
import 'scope.dart';
import 'song_row.dart';

class NowPlayingScreen extends StatelessWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final player = scope.player;
    final theme = Theme.of(context);
    return ValueListenableBuilder(
      valueListenable: player.current,
      builder: (context, song, _) {
        if (song == null) return const Scaffold();
        final library = scope.app.libraries
            .where((l) => l.songs.any((s) => s.key == song.key))
            .firstOrNull;
        return Scaffold(
          appBar: AppBar(
            title: Text(library?.name ?? ''),
            actions: [FavouriteButton(song), const SizedBox(width: 8)],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          Text(
                            song.details.title,
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 16),
                          if (library != null)
                            for (final link in linksOf(library, song))
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(link.icon),
                                title: Text(link.name),
                                subtitle: Text(link.label),
                                onTap: () => link.go(context),
                              ),
                        ],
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
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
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
