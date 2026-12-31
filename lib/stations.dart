/// The bundled stations and songs. Nothing is ever read from the folder
/// itself, so files left out on purpose stay out.
library;

import 'dart:convert';

class Song {
  const Song({
    required this.file,
    required this.title,
    this.altFile,
    this.film,
    this.singers = const [],
  });

  factory Song.fromJson(Map<String, dynamic> j) => Song(
    file: j['file'] as String,
    title: j['title'] as String,
    altFile: j['altFile'] as String?,
    film: j['film'] as String?,
    singers: List.unmodifiable((j['singers'] as List? ?? const []).cast()),
  );

  /// Path below the chosen folder, such as `ARTIST/40000031Chupchup.mp3`.
  final String file;

  /// Another name for the same file, tried when [file] will not open.
  final String? altFile;
  final String title;
  final String? film;
  final List<String> singers;

  /// Film and singers in one line. Empty when neither is known.
  String get about =>
      [?film, if (singers.isNotEmpty) singers.join(', ')].join(' · ');
}

class Station {
  Station({required this.name, required this.group, required this.songs});

  final String name;
  final String group;

  /// In songlist order.
  final List<Song> songs;

  static const movies = 'Movies';

  /// One film rather than a Carvaan station.
  bool get isMovie => group == movies;

  /// Geetmala titles nearly all start with "Commentary", so A to Z would not
  /// help there. It keeps its broadcast order.
  bool get canSort => name != 'Geetmala';

  late final List<Song> _byTitle = [...songs]
    ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

  List<Song> inOrder({required bool alphabetical}) =>
      alphabetical && canSort ? _byTitle : songs;
}

/// Each film as a station of its own, A to Z. Ghazals, instrumentals, classical
/// and Geetmala are left out: what they call a film is usually an album.
List<Station> moviesOf(List<Station> stations) {
  final notFilms = {
    for (final s in stations)
      if (s.group == 'More') ...s.songs,
  };
  final films = <String, (String, Set<Song>)>{};
  for (final station in stations) {
    for (final song in station.songs) {
      final film = song.film;
      if (film == null || notFilms.contains(song)) continue;
      // "Woh Kaun Thi" and "Woh Kaun Thi ?" are one film.
      final key = film.toLowerCase().replaceAll(_notWord, '');
      films.putIfAbsent(key, () => (film, {})).$2.add(song);
    }
  }
  return [
    for (final (name, songs) in films.values)
      Station(
        name: name,
        group: Station.movies,
        songs: List.unmodifiable(songs),
      ),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

final _notWord = RegExp(r'[^\p{L}\p{N}]', unicode: true);

List<Station> parseStations(String source) {
  final json = jsonDecode(source) as Map<String, dynamic>;
  if (json['version'] != 1) {
    throw FormatException('Unknown stations version: ${json['version']}');
  }
  final songs = [
    for (final s in json['songs'] as List)
      Song.fromJson(s as Map<String, dynamic>),
  ];
  return [
    for (final s in (json['stations'] as List).cast<Map<String, dynamic>>())
      Station(
        name: s['name'] as String,
        group: s['group'] as String,
        songs: List.unmodifiable([
          for (final i in s['songs'] as List) songs[i as int],
        ]),
      ),
  ];
}
