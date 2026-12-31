/// Turns the files of one picked folder into songs. Plain Dart.
library;

import 'catalogue.dart';
import 'cleaning.dart';
import 'matcher.dart';
import 'normaliser.dart';

/// What was read from inside a file.
class FileInfo {
  const FileInfo({
    this.tags = const RawTags(),
    this.length,
    this.damaged = false,
  });

  factory FileInfo.fromJson(Map<String, dynamic> j) => FileInfo(
    tags: RawTags(
      title: j['title'] as String?,
      artist: j['artist'] as String?,
      album: j['album'] as String?,
      composer: j['composer'] as String?,
    ),
    length: j['ms'] == null ? null : Duration(milliseconds: j['ms'] as int),
    damaged: j['damaged'] as bool? ?? false,
  );

  final RawTags tags;
  final Duration? length;

  /// The file could not be opened, so it is left out of the library.
  final bool damaged;

  Map<String, dynamic> toJson() => {
    'title': ?tags.title,
    'artist': ?tags.artist,
    'album': ?tags.album,
    'composer': ?tags.composer,
    'ms': ?length?.inMilliseconds,
    if (damaged) 'damaged': true,
  };
}

class LibraryFile {
  const LibraryFile({
    required this.path,
    required this.uri,
    required this.size,
    required this.modified,
    this.info,
  });

  factory LibraryFile.fromJson(Map<String, dynamic> j) => LibraryFile(
    path: j['path'] as String,
    uri: j['uri'] as String,
    size: j['size'] as int,
    modified: j['modified'] as int,
    info: j['info'] == null
        ? null
        : FileInfo.fromJson((j['info'] as Map).cast<String, dynamic>()),
  );

  final String path;
  final String uri;
  final int size;
  final int modified;

  /// Null until something needs it. Most files are known by path alone, and
  /// opening thousands of files is slow.
  final FileInfo? info;

  bool unchangedFrom(LibraryFile other) =>
      size == other.size && modified == other.modified;

  LibraryFile withInfo(FileInfo? info) => LibraryFile(
    path: path,
    uri: uri,
    size: size,
    modified: modified,
    info: info,
  );

  Map<String, dynamic> toJson() => {
    'path': path,
    'uri': uri,
    'size': size,
    'modified': modified,
    'info': ?info?.toJson(),
  };
}

/// Keeps what is already known about files that have not changed.
List<LibraryFile> mergeScan(List<LibraryFile> old, List<LibraryFile> found) {
  final known = {for (final f in old) f.path: f};
  return [
    for (final f in found)
      if (known[f.path] case final k? when f.unchangedFrom(k))
        f.withInfo(k.info)
      else
        f,
  ];
}

class Song {
  Song({
    required this.key,
    required this.path,
    required this.uri,
    required this.details,
    this.spareUri,
    this.needsSorting = false,
    this.candidates = const [],
  });

  /// Identifies the song in user data. Stays the same across rescans.
  final String key;
  final String path;
  final String uri;

  /// A second copy of the same recording, tried when [uri] will not open.
  final String? spareUri;
  final SongDetails details;
  final bool needsSorting;
  final List<SongDetails> candidates;

  late final String searchText = [
    details.title,
    ?details.film,
    ...details.singers,
    ?details.music,
    ?details.author,
    ?details.folder,
  ].map((s) => ' ${normalise(s)} ').join('|');

  Song corrected(SongDetails details) => Song(
    key: key,
    path: path,
    uri: uri,
    spareUri: spareUri,
    details: details,
  );
}

class LibraryBuild {
  const LibraryBuild(this.songs, this.needInfo);

  final List<Song> songs;

  /// Paths whose [FileInfo] would improve the result.
  final Set<String> needInfo;
}

class _Item {
  _Item(this.file, this.key, this.match);

  final LibraryFile file;
  final String key;
  final MatchResult match;
  String? spareUri;
}

LibraryBuild buildLibrary({
  required SongMatcher matcher,
  required String rootName,
  required List<LibraryFile> files,
}) {
  final needInfo = <String>{};
  final groups = <String, List<_Item>>{};

  for (final file in files) {
    final info = file.info;
    if (info?.damaged ?? false) continue;
    final scanned = ScannedFile(
      rootName: rootName,
      relativePath: file.path,
      tags: info?.tags ?? const RawTags(),
    );
    final match = matcher.match(scanned);
    final byName =
        match.source == MatchSource.path ||
        match.source == MatchSource.correction;
    if (!byName && info == null) needInfo.add(file.path);

    final d = match.details;
    final group = '${d.kind.name}|${d.lang}|${d.folder}|${normalise(d.title)}';
    final item = _Item(file, SongMatcher.correctionKey(scanned), match);
    final same = groups[group] ??= [];

    final copyOf = same.where((o) => _isCopy(o, item, needInfo)).firstOrNull;
    if (copyOf != null) {
      copyOf.spareUri ??= file.uri;
    } else {
      same.add(item);
    }
  }

  return LibraryBuild([
    for (final group in groups.values)
      for (final i in group)
        Song(
          key: i.key,
          path: i.file.path,
          uri: i.file.uri,
          spareUri: i.spareUri,
          details: i.match.details,
          needsSorting: i.match.needsSorting,
          candidates: i.match.candidates,
        ),
  ], needInfo);
}

bool _isCopy(_Item a, _Item b, Set<String> needInfo) {
  // The catalogue lists both paths under one entry.
  if (a.match.source == MatchSource.path &&
      b.match.source == MatchSource.path &&
      identical(a.match.details, b.match.details)) {
    return true;
  }
  final aLength = a.file.info?.length, bLength = b.file.info?.length;
  if (aLength == null || bLength == null) {
    for (final i in [a, b]) {
      if (i.file.info == null) needInfo.add(i.file.path);
    }
    return false;
  }
  return isDuplicate(
    a: a.match.details,
    aLength: aLength,
    b: b.match.details,
    bLength: bLength,
  );
}
