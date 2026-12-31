import 'package:material_ui/material_ui.dart';

import 'folder.dart';
import 'stations.dart';
import 'store.dart';

/// The chosen folder and the theme.
class AppState extends ChangeNotifier {
  AppState({
    required this._access,
    required this._store,
    required this.stations,
  });

  final FolderAccess _access;
  final Store _store;
  final List<Station> stations;

  /// Null only until the first setup is finished.
  SongFolder? folder;

  /// False when the folder cannot be read, for example without the SD card.
  bool reachable = true;
  ThemeMode theme = ThemeMode.system;

  Future<void> load() async {
    final saved = await _store.read('folder');
    if (saved is Map) folder = SongFolder.fromJson(saved.cast());
    final settings = await _store.read('settings');
    if (settings is Map) {
      theme =
          ThemeMode.values.asNameMap()[settings['theme']] ?? ThemeMode.system;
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
    final picked = await _access.pick();
    if (picked == null) return false;
    await _store.write('folder', picked.toJson());
    final old = folder;
    folder = picked;
    reachable = true;
    notifyListeners();
    if (old != null && old.uri != picked.uri) await _access.release(old);
    return true;
  }

  void setTheme(ThemeMode mode) {
    theme = mode;
    notifyListeners();
    _store.write('settings', {'theme': mode.name});
  }
}
