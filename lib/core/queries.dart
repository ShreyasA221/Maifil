/// Every list in the app is one of these queries, never a stored playlist.
library;

import 'catalogue.dart';
import 'library.dart';
import 'normaliser.dart';

enum SongSort { title, film, singer, music }

enum NameKind { singer, music, film }

/// Songs of one kind in one language.
List<Song> songsIn(Iterable<Song> songs, String lang, SongKind kind) => [
  for (final s in songs)
    if (s.details.folder == null &&
        s.details.lang == lang &&
        s.details.kind == kind)
      s,
];

/// Hindi and Marathi songs together, without instrumentals and the like.
List<Song> sungSongs(Iterable<Song> songs) => [
  for (final s in songs)
    if (s.details.folder == null && s.details.kind == SongKind.song) s,
];

/// Categories other than Hindi and Marathi, in A to Z order.
List<String> foldersOf(Iterable<Song> songs) =>
    {for (final s in songs) ?s.details.folder}.toList()..sort(_compare);

/// Story order where there is one, then grouped by author, then by title.
List<Song> songsInFolder(Iterable<Song> songs, String folder) =>
    [
      for (final s in songs)
        if (s.details.folder == folder) s,
    ]..sort((a, b) {
      final x = a.details, y = b.details;
      final order = (x.order ?? 1 << 30).compareTo(y.order ?? 1 << 30);
      if (order != 0) return order;
      final author = _compare(x.author ?? '', y.author ?? '');
      return author != 0 ? author : _compare(x.title, y.title);
    });

List<String> namesOf(Song song, NameKind kind) => switch (kind) {
  NameKind.singer => song.details.singers,
  NameKind.music => [?song.details.music],
  NameKind.film => [?song.details.film],
};

/// Each name with its number of songs.
List<(String, int)> namesIn(
  Iterable<Song> songs,
  NameKind kind, {
  bool alphabetical = false,
}) {
  final counts = <String, int>{};
  for (final s in songs) {
    for (final name in namesOf(s, kind).toSet()) {
      counts[name] = (counts[name] ?? 0) + 1;
    }
  }
  return [for (final e in counts.entries) (e.key, e.value)]..sort((a, b) {
    final byCount = alphabetical ? 0 : b.$2.compareTo(a.$2);
    return byCount != 0 ? byCount : _compare(a.$1, b.$1);
  });
}

List<Song> songsBy(Iterable<Song> songs, NameKind kind, String name) => [
  for (final s in songs)
    if (namesOf(s, kind).contains(name)) s,
];

/// Songs missing the sorted-by field come last.
List<Song> sortSongs(Iterable<Song> songs, SongSort sort) {
  String field(Song s) => switch (sort) {
    SongSort.title => s.details.title,
    SongSort.film => s.details.film ?? '',
    SongSort.singer => s.details.singers.join(', '),
    SongSort.music => s.details.music ?? '',
  }.toLowerCase();

  final keyed = [
    for (final s in songs) (field(s), s.details.title.toLowerCase(), s),
  ];
  keyed.sort((a, b) {
    if (a.$1.isEmpty != b.$1.isEmpty) return a.$1.isEmpty ? 1 : -1;
    final c = a.$1.compareTo(b.$1);
    return c != 0 ? c : a.$2.compareTo(b.$2);
  });
  return [for (final k in keyed) k.$3];
}

/// Every word must be found somewhere in the title, film, singers or music
/// director. Sung songs come before everything else.
List<Song> searchSongs(Iterable<Song> songs, String query) {
  final words = normaliseWords(query);
  if (words.isEmpty) return const [];
  final phrase = ' ${words.join(' ')}';

  final hits = <(int, int, int, Song)>[];
  var n = 0;
  for (final s in songs) {
    final text = s.searchText;
    var score = 0;
    for (final w in words) {
      if (text.contains(' $w')) {
        score += 2;
      } else if (w.length > 2 && text.contains(w)) {
        score += 1;
      } else {
        score = -1;
        break;
      }
    }
    if (score < 0) continue;
    if (text.startsWith(phrase)) {
      score += 9;
    } else if (text.contains(phrase)) {
      score += 4;
    }
    final sung = s.details.kind == SongKind.song ? 0 : 1;
    hits.add((sung, -score, n++, s));
  }
  hits.sort((a, b) {
    if (a.$1 != b.$1) return a.$1 - b.$1;
    return a.$2 != b.$2 ? a.$2 - b.$2 : a.$3 - b.$3;
  });
  return [for (final h in hits) h.$4];
}

int _compare(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());
