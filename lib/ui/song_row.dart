import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/catalogue.dart';
import '../core/library.dart';
import '../core/queries.dart';
import 'edit_screen.dart';
import 'names_screen.dart';
import 'scope.dart';

class SongRow extends StatelessWidget {
  const SongRow({
    super.key,
    required this.library,
    required this.song,
    required this.onPlay,
    this.sorting = false,
    this.showMusic = false,
  });

  final MusicLibrary library;
  final Song song;
  final VoidCallback onPlay;
  final bool sorting;
  final bool showMusic;

  @override
  Widget build(BuildContext context) {
    final player = Scope.of(context).player;
    final colors = Theme.of(context).colorScheme;
    final d = song.details;
    final about = [
      if (showMusic) ?d.music,
      ?d.film,
      if (d.singers.isNotEmpty) d.singers.join(', '),
      ?d.author,
      if (d.kind == SongKind.instrumental && d.folder == null) 'Instrumental',
    ].join(' · ');

    return ValueListenableBuilder(
      valueListenable: player.current,
      builder: (context, current, _) {
        final playing = current?.key == song.key;
        return Material(
          color: playing
              ? colors.secondaryContainer.withValues(alpha: 0.45)
              : Colors.transparent,
          child: InkWell(
            onTap: playing ? player.toggle : onPlay,
            onLongPress: () => open(context, EditScreen(song)),
            child: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            color: playing ? colors.primary : null,
                            fontWeight: playing ? FontWeight.w500 : null,
                          ),
                        ),
                        if (about.isNotEmpty)
                          Text(
                            about,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (sorting)
                    IconButton(
                      tooltip: 'Edit details',
                      onPressed: () => open(context, EditScreen(song)),
                      icon: const Icon(Icons.edit_outlined),
                    )
                  else ...[
                    FavouriteButton(song),
                    IconButton(
                      tooltip: 'More',
                      onPressed: () => _more(context),
                      icon: const Icon(Icons.more_vert),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _more(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final link in linksOf(library, song))
              ListTile(
                leading: Icon(link.icon),
                title: Text(link.name),
                subtitle: Text(link.label),
                onTap: () {
                  Navigator.pop(sheet);
                  link.go(context);
                },
              ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit details'),
              onTap: () {
                Navigator.pop(sheet);
                open(context, EditScreen(song));
              },
            ),
          ],
        ),
      ),
    ),
  );
}

typedef NameLink = ({
  IconData icon,
  String label,
  String name,
  void Function(BuildContext) go,
});

/// The film and people of a song, each leading to all of their songs.
List<NameLink> linksOf(MusicLibrary library, Song song) {
  if (song.details.folder != null || song.details.kind != SongKind.song) {
    return const [];
  }
  return [
    for (final (kind, icon, label) in const [
      (NameKind.film, Icons.movie_outlined, 'Film'),
      (NameKind.singer, Icons.mic_none, 'Singer'),
      (NameKind.music, Icons.piano, 'Music director'),
    ])
      for (final name in namesOf(song, kind))
        (
          icon: icon,
          label: label,
          name: name,
          go: (context) =>
              openName(context, library, kind, name, song.details.lang),
        ),
  ];
}

class FavouriteButton extends StatelessWidget {
  const FavouriteButton(this.song, {super.key});

  final Song song;

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final on = app.isFavourite(song);
        final light = Theme.of(context).brightness == Brightness.light;
        return IconButton(
          tooltip: on ? 'Remove from favourites' : 'Add to favourites',
          isSelected: on,
          onPressed: () => app.toggleFavourite(song),
          icon: Icon(
            on ? Icons.favorite : Icons.favorite_border,
            color: on ? Color(light ? 0xFFC5221F : 0xFFF28B82) : null,
          ),
        );
      },
    );
  }
}
