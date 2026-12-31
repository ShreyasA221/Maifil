import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/catalogue.dart';
import '../core/queries.dart';
import 'mini_player.dart';
import 'names_screen.dart';
import 'scope.dart';
import 'search_screen.dart';
import 'song_list_screen.dart';
import 'tiles.dart';

const languages = {'hi': 'Hindi', 'mr': 'Marathi'};

class LibraryScreen extends StatelessWidget {
  const LibraryScreen(this.library, {super.key});

  final MusicLibrary library;

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    return Scaffold(
      appBar: AppBar(
        title: Text(library.name),
        actions: [
          IconButton(
            tooltip: 'Search',
            onPressed: () => open(context, SearchScreen(library)),
            icon: const Icon(Icons.search),
          ),
        ],
      ),
      bottomNavigationBar: const MiniPlayer(),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          if (!library.loaded && library.problem == null) {
            return Center(child: Text(library.progress ?? 'Opening'));
          }
          if (library.songs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(library.problem ?? 'No songs in this folder.'),
              ),
            );
          }
          return CustomScrollView(
            slivers: [
              ..._sections(context, app),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _sections(BuildContext context, AppState app) {
    TileData list(
      IconData icon,
      String title,
      SongQuery query, {
      String? heading,
      bool keepOrder = false,
      bool sorting = false,
    }) => TileData(
      icon,
      title,
      songCount(query().length),
      () => open(
        context,
        SongListScreen(
          library: library,
          title: heading ?? title,
          query: query,
          keepOrder: keepOrder,
          sorting: sorting,
        ),
      ),
    );

    TileData names(IconData icon, String title, NameKind kind, String lang) {
      List<(String, int)> query({bool alphabetical = false}) => namesIn(
        songsIn(library.songs, lang, SongKind.song),
        kind,
        alphabetical: alphabetical,
      );
      return TileData(
        icon,
        title,
        '${query().length}',
        () => open(
          context,
          NamesScreen(
            library: library,
            title: '${languages[lang]} ${title.toLowerCase()}',
            kind: kind,
            lang: lang,
          ),
        ),
      );
    }

    final songs = library.songs;
    return [
      TileGrid(
        tiles: [
          list(Icons.queue_music, 'All songs', () => sungSongs(library.songs)),
          list(
            Icons.favorite_border,
            'Favourites',
            () => library.songs.where(app.isFavourite).toList(),
          ),
          if (songs.any((s) => s.needsSorting))
            list(
              Icons.rule,
              'To sort',
              () => library.songs.where((s) => s.needsSorting).toList(),
              sorting: true,
            ),
        ],
      ),
      for (final MapEntry(key: lang, value: language) in languages.entries)
        if (songs.any(
          (s) => s.details.lang == lang && s.details.folder == null,
        ))
          TileGrid(
            heading: language,
            tiles: [
              list(
                Icons.music_note,
                'Songs',
                () => songsIn(library.songs, lang, SongKind.song),
                heading: '$language songs',
              ),
              names(Icons.mic_none, 'Singers', NameKind.singer, lang),
              names(Icons.piano, 'Music directors', NameKind.music, lang),
              names(Icons.movie_outlined, 'Films', NameKind.film, lang),
              for (final (kind, icon, title) in const [
                (SongKind.instrumental, Icons.graphic_eq, 'Instrumentals'),
                (SongKind.classical, Icons.album_outlined, 'Classical'),
                (SongKind.geetmala, Icons.radio, 'Geetmala'),
              ])
                if (songsIn(songs, lang, kind).isNotEmpty)
                  list(
                    icon,
                    title,
                    () => songsIn(library.songs, lang, kind),
                    heading: kind == SongKind.instrumental
                        ? '$language instrumentals'
                        : title,
                    keepOrder: kind == SongKind.geetmala,
                  ),
            ],
          ),
      if (foldersOf(songs) case final folders when folders.isNotEmpty)
        TileGrid(
          heading: 'Other folders',
          tiles: [
            for (final folder in folders)
              list(
                Icons.folder_outlined,
                folder,
                () => songsInFolder(library.songs, folder),
                keepOrder: true,
              ),
          ],
        ),
    ];
  }
}
