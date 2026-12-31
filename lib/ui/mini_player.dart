import 'package:material_ui/material_ui.dart';

import 'now_playing_screen.dart';
import 'scope.dart';

/// Stays at the bottom of every screen except Now playing.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final player = Scope.of(context).player;
    final colors = Theme.of(context).colorScheme;
    return ValueListenableBuilder(
      valueListenable: player.current,
      builder: (context, song, _) {
        if (song == null) return const SizedBox.shrink();
        final d = song.details;
        final about = [
          ?d.film,
          if (d.singers.isNotEmpty) d.singers.join(', '),
        ].join(' · ');
        return Material(
          color: colors.surface,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListenableBuilder(
                  listenable: Listenable.merge([
                    player.output.position,
                    player.output.length,
                  ]),
                  builder: (_, _) {
                    final length = player.output.length.value.inMilliseconds;
                    final at = player.output.position.value.inMilliseconds;
                    return LinearProgressIndicator(
                      minHeight: 2,
                      value: length == 0 ? 0 : (at / length).clamp(0, 1),
                    );
                  },
                ),
                ListTile(
                  onTap: () => open(context, const NowPlayingScreen()),
                  title: Text(
                    d.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: about.isEmpty
                      ? null
                      : Text(
                          about,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ValueListenableBuilder(
                        valueListenable: player.output.playing,
                        builder: (_, playing, _) => IconButton(
                          tooltip: playing ? 'Pause' : 'Play',
                          iconSize: 32,
                          color: colors.primary,
                          onPressed: player.toggle,
                          icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next',
                        onPressed: player.next,
                        icon: const Icon(Icons.skip_next),
                      ),
                    ],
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
