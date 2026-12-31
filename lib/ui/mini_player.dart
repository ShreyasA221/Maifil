import 'package:material_ui/material_ui.dart';

import 'artwork.dart';
import 'now_playing_screen.dart';
import 'play_icon.dart';
import 'scope.dart';
import 'swipe_controls.dart';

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
        final about = song.about;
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
                SwipeControls(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    onTap: () => open(context, const NowPlayingScreen()),
                    leading: SizedBox.square(
                      dimension: 44,
                      child: CoverArt(song),
                    ),
                    title: Text(
                      song.title,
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
                            icon: PlayIcon(player),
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
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
