/// The bundled, read-only catalogue.
library;

import 'dart:convert';

enum SongKind { song, instrumental, classical, geetmala, other }

enum SongSet { carvaan, personal, wanted }

/// What is known about a song. Blank fields stay null or empty.
class SongDetails {
  const SongDetails({
    required this.title,
    this.film,
    this.singers = const [],
    this.music,
    this.lang,
    this.kind = SongKind.song,
    this.folder,
    this.order,
    this.author,
    this.year,
    this.unverified = false,
  });

  factory SongDetails.fromJson(Map<String, dynamic> json) => SongDetails(
    title: json['title'] as String,
    film: json['film'] as String?,
    singers: List.unmodifiable(
      (json['singers'] as List? ?? const []).cast<String>(),
    ),
    music: json['music'] as String?,
    lang: json['lang'] as String?,
    kind: SongKind.values.byName(json['kind'] as String),
    folder: json['folder'] as String?,
    order: json['order'] as int?,
    author: json['author'] as String?,
    year: json['year'] as String?,
    unverified: json['unverified'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'title': title,
    'film': ?film,
    if (singers.isNotEmpty) 'singers': singers,
    'music': ?music,
    'lang': ?lang,
    'kind': kind.name,
    'folder': ?folder,
    'order': ?order,
    'author': ?author,
    'year': ?year,
    if (unverified) 'unverified': true,
  };

  final String title;
  final String? film;
  final List<String> singers;
  final String? music;

  /// `hi`, `mr` or null.
  final String? lang;
  final SongKind kind;

  /// Category for anything that is not Hindi or Marathi, such as `English`.
  final String? folder;
  final int? order;
  final String? author;
  final String? year;
  final bool unverified;

  bool get hasCredits => film != null || singers.isNotEmpty || music != null;
}

class CatalogueEntry {
  const CatalogueEntry({
    required this.details,
    required this.set,
    this.files = const [],
    this.top300 = false,
  });

  factory CatalogueEntry.fromJson(Map<String, dynamic> json) => CatalogueEntry(
    details: SongDetails.fromJson(json),
    set: SongSet.values.byName(json['set'] as String),
    files: List.unmodifiable(
      (json['files'] as List? ?? const []).cast<String>(),
    ),
    top300: json['top300'] as bool? ?? false,
  );

  final SongDetails details;
  final SongSet set;

  /// Paths relative to the collection root. Empty for `wanted` songs.
  final List<String> files;
  final bool top300;
}

class Catalogue {
  const Catalogue(this.entries);

  factory Catalogue.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    if (json['version'] != 1) {
      throw FormatException('Unknown catalogue version: ${json['version']}');
    }
    return Catalogue([
      for (final song in json['songs'] as List)
        CatalogueEntry.fromJson(song as Map<String, dynamic>),
    ]);
  }

  final List<CatalogueEntry> entries;
}
