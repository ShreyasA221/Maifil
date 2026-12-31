import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'folder.dart';
import 'search.dart';
import 'stations.dart';
import 'store.dart';

/// How stations, movies and songs are laid out.
enum BrowseView { big, small, list }

/// The chosen folder and how things are shown.
class AppState extends ChangeNotifier {
  AppState({
    required this._access,
    required this._store,
    required this.stations,
  });

  final FolderAccess _access;
  final Store _store;
  final List<Station> stations;
  late final List<Station> movies = moviesOf(stations);
  late final Map<Song, Station> _movieOf = {
    for (final m in movies)
      for (final s in m.songs) s: m,
  };

  late final search = Search(stations, movies);
  late final Map<Song, Station> _stationOf = {
    for (final station in stations.reversed)
      for (final s in station.songs) s: station,
  };

  /// The first station with a song, usually its singer's. A song found by
  /// searching plays there, so that music follows it.
  Station stationOf(Song song) => _stationOf[song]!;

  /// The film a song is from, if it is a film song.
  Station? movieOf(Song song) => _movieOf[song];

  /// Null only until the first setup is finished.
  SongFolder? folder;

  /// False when the folder cannot be read, for example without the SD card.
  bool reachable = true;

  /// True from opening the folder picker until the choice has been checked.
  bool checking = false;
  ThemeMode theme = ThemeMode.system;
  BrowseView view = BrowseView.big;

  /// Films with the most songs first, instead of A to Z.
  bool fullestMoviesFirst = false;

  String? _coverFile;
  Future<Uint8List?>? _cover;

  Future<void> load() async {
    final saved = await _store.read('folder');
    if (saved is Map) folder = SongFolder.fromJson(saved.cast());
    final settings = await _store.read('settings');
    if (settings is Map) {
      theme =
          ThemeMode.values.asNameMap()[settings['theme']] ?? ThemeMode.system;
      view = BrowseView.values.asNameMap()[settings['view']] ?? BrowseView.big;
      fullestMoviesFirst = settings['fullestMoviesFirst'] == true;
    }
    notifyListeners();
  }

  /// Looks again whether the folder can be read.
  Future<bool> check() async {
    final folder = this.folder;
    if (folder == null) return false;
    final ok = await _access.canRead(folder);
    if (ok != reachable) {
      reachable = ok;
      notifyListeners();
    }
    return ok;
  }

  /// Returns false when nothing was chosen. Throws [FolderProblem] when the
  /// choice was wrong; the folder in use then stays as it was.
  Future<bool> pickFolder() async {
    if (checking) return false;
    checking = true;
    notifyListeners();
    try {
      return await _pickFolder();
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  Future<bool> _pickFolder() async {
    final picked = await _access.pick();
    if (picked == null) return false;
    await _store.write('folder', picked.toJson());
    final old = folder;
    folder = picked;
    _coverFile = null;
    reachable = true;
    notifyListeners();
    if (old != null && old.uri != picked.uri) await _access.release(old);
    return true;
  }

  /// Kept for one song, as several places show the cover of the current one.
  Future<Uint8List?> coverOf(Song song) {
    if (_coverFile != song.file) {
      _coverFile = song.file;
      _cover = _readCover(song);
    }
    return _cover!;
  }

  Future<Uint8List?> _readCover(Song song) async {
    for (final file in [song.file, ?song.altFile]) {
      try {
        final bytes = await _access.cover(folder!.uriOf(file));
        if (bytes != null) return bytes;
      } catch (e) {
        debugPrint('No cover from $file: $e');
      }
    }
    return null;
  }

  void setTheme(ThemeMode mode) {
    theme = mode;
    _saveSettings();
  }

  void setView(BrowseView value) {
    view = value;
    _saveSettings();
  }

  void setFullestMoviesFirst(bool value) {
    fullestMoviesFirst = value;
    _saveSettings();
  }

  void _saveSettings() {
    notifyListeners();
    _store.write('settings', {
      'theme': theme.name,
      'view': view.name,
      'fullestMoviesFirst': fullestMoviesFirst,
    });
  }
}
