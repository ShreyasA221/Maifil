import 'package:material_ui/material_ui.dart';

import '../player.dart';

/// Play or pause, or a spinner while a song is being opened.
class PlayIcon extends StatelessWidget {
  const PlayIcon(this.player, {super.key});

  final Player player;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([player.loading, player.output.playing]),
    builder: (context, _) {
      if (player.loading.value) {
        final icon = IconTheme.of(context);
        return SizedBox.square(
          dimension: icon.size,
          child: Padding(
            padding: EdgeInsets.all((icon.size ?? 24) * 0.12),
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: icon.color,
              semanticsLabel: 'Opening song',
            ),
          ),
        );
      }
      return Icon(player.output.playing.value ? Icons.pause : Icons.play_arrow);
    },
  );
}
