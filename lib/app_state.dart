import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import 'core/catalogue.dart';
import 'core/library.dart';
import 'core/matcher.dart';
import 'core/user_data.dart';
import 'device.dart';
import 'store.dart';

/// One folder the user picked. Its songs never mix with another library's.
class MusicLibrary {
  MusicLibrary({
    required this.id,
    required this.name,
    required this.folderName,
    required this.uri,
  });

  factory MusicLibrary.fromJson(Map<String, dynamic> j) => MusicLibrary(
    id: j['id'] as String,
    name: j['name'] as String,
    folderName: j['folderName'] as String,
    uri: j['uri'] as String,
  );

  final String id;
  String name;
  final String folderName;
  final String uri;

  List<LibraryFile> files = const [];
  List<Song> songs = const [];
  bool loaded = false;

  /// Shown under the name while working, such as `Reading 40 of 200`.
  String? progress;

  /// Set when the last scan failed. The songs found earlier stay listed.
  String? problem;

  /// Goes up whenever [songs] changes, so lists know to refresh.
  int revision = 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'folderName': folderName,
    'uri': uri,
  };
}

class AppState extends ChangeNotifier {
  AppState({
    required this._device,
    required this._store,
    required this._catalogueJson,
  });

  final Device _device;
  final Store _store;
  final String _catalogueJson;

  final List<MusicLibrary> libraries = [];
  UserData _user = UserData();
  bool ready = false;

  static const _batch = 40;

  /// Shows what was found last time, then looks for new songs.
  Future<void> start() async {
    final user = await _store.read('user');
    if (user != null) {
      try {
        _user = UserData.fromJson((user as Map).cast());
      } catch (_) {
        await _store.setAside('user');
      }
    }
    final saved = await _store.read('libraries');
    for (final j in saved as List? ?? const []) {
      libraries.add(MusicLibrary.fromJson((j as Map).cast()));
    }
    ready = true;
    notifyListeners();

    for (final library in libraries) {
      try {
        final index = await _store.read('index-${library.id}');
        library.files = [
          for (final j in index as List? ?? const [])
            LibraryFile.fromJson((j as Map).cast()),
        ];
      } catch (_) {
        library.files = const []; // The index can always be rebuilt.
      }
      if (library.files.isNotEmpty) {
        await _build(library, library.files);
        library.loaded = true;
        notifyListeners();
      }
    }
  }

  Future<void> rescanAll() async {
    for (final library in [...libraries]) {
      await rescan(library);
    }
  }

  /// Returns the library for the picked folder, or null if none was picked.
  Future<MusicLibrary?> addFolder() async {
    final picked = await _device.pickFolder();
    if (picked == null) return null;
    var library = libraries.where((l) => l.uri == picked.uri).firstOrNull;
    if (library == null) {
      library = MusicLibrary(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: picked.name,
        folderName: picked.name,
        uri: picked.uri,
      );
      libraries.add(library);
      await _saveLibraries();
    }
    unawaited(rescan(library));
    return library;
  }

  Future<void> rename(MusicLibrary library, String name) {
    library.name = name;
    notifyListeners();
    return _saveLibraries();
  }

  Future<void> _saveLibraries() =>
      _store.write('libraries', [for (final l in libraries) l.toJson()]);

  Future<void> rescan(MusicLibrary library) async {
    if (library.progress != null) return;
    _progress(library, 'Looking for songs');
    try {
      final found = await _device.listAudio(library.uri);
      var files = mergeScan(library.files, found);
      var needInfo = await _build(library, files);
      library.loaded = true;

      // Tags can reveal a title that then needs comparing by length, so a
      // second round may be needed.
      for (var round = 0; round < 3 && needInfo.isNotEmpty; round++) {
        files = await _readInfo(library, files, needInfo);
        needInfo = await _build(library, files);
      }
      library
        ..files = files
        ..problem = null;
      await _store.write('index-${library.id}', [
        for (final f in files) f.toJson(),
      ]);
    } catch (e) {
      library.problem = 'Could not read this folder. If it is on an SD card, check the card is in.';
      debugPrint('Scan failed: $e');
    } finally {
      library.progress = null;
      notifyListeners();
    }
  }

  Future<List<LibraryFile>> _readInfo(
    MusicLibrary library,
    List<LibraryFile> files,
    Set<String> paths,
  ) async {
    final wanted = [
      for (final f in files)
        if (paths.contains(f.path)) f,
    ];
    final info = <String, FileInfo>{};
    for (var i = 0; i < wanted.length; i += _batch) {
      _progress(library, 'Reading ${i + 1} of ${wanted.length}');
      final batch = wanted.skip(i).take(_batch).toList();
      final read = await _device.readInfo([for (final f in batch) f.uri]);
      for (final (n, f) in batch.indexed) {
        info[f.path] = read[n];
      }
    }
    return [
      for (final f in files)
        if (info[f.path] case final i?) f.withInfo(i) else f,
    ];
  }

  void _progress(MusicLibrary library, String text) {
    library.progress = text;
    notifyListeners();
  }

  Future<Set<String>> _build(
    MusicLibrary library,
    List<LibraryFile> files,
  ) async {
    final result = await _buildInBackground(
      _catalogueJson,
      Map.of(_user.corrections),
      library.folderName,
      files,
    );
    // An edit made while this was running must not be lost.
    library
      ..songs = [
        for (final s in result.songs)
          if (_user.corrections[s.key] case final c?) s.corrected(c) else s,
      ]
      ..revision += 1;
    notifyListeners();
    return result.needInfo;
  }

  // Static so that the isolate is sent only these values.
  static Future<LibraryBuild> _buildInBackground(
    String catalogue,
    Map<String, SongDetails> corrections,
    String rootName,
    List<LibraryFile> files,
  ) => Isolate.run(
    () => buildLibrary(
      matcher: SongMatcher(
        Catalogue.parse(catalogue),
        corrections: corrections,
      ),
      rootName: rootName,
      files: files,
    ),
  );

  bool isFavourite(Song song) => _user.favourites.contains(song.key);

  void toggleFavourite(Song song) {
    if (!_user.favourites.remove(song.key)) _user.favourites.add(song.key);
    notifyListeners();
    _store.write('user', _user.toJson());
  }

  /// Remembers [details] for this file from now on.
  Future<void> correct(Song song, SongDetails details) {
    _user.corrections[song.key] = details;
    for (final library in libraries) {
      final i = library.songs.indexWhere((s) => s.key == song.key);
      if (i < 0) continue;
      library
        ..songs = ([...library.songs]..[i] = song.corrected(details))
        ..revision += 1;
    }
    notifyListeners();
    return _store.write('user', _user.toJson());
  }

  Song? songByKey(String key) {
    for (final library in libraries) {
      for (final song in library.songs) {
        if (song.key == key) return song;
      }
    }
    return null;
  }
}
