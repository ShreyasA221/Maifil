import 'dart:convert';
import 'dart:io';

/// Small JSON files in the app's private folder. A crash while saving leaves
/// the previous version in place.
class Store {
  Store(this.dir);

  final String dir;
  final _writes = <String, Future<void>>{};

  Future<Object?> read(String name) async {
    final file = File('$dir/$name.json');
    if (!await file.exists()) return null;
    try {
      return jsonDecode(await file.readAsString());
    } on FormatException {
      // Keep the unreadable file instead of letting the next save replace it.
      await setAside(name);
      return null;
    }
  }

  Future<void> setAside(String name) => File('$dir/$name.json').rename(
    '$dir/$name.unreadable-${DateTime.now().millisecondsSinceEpoch}.json',
  );

  /// Saves to one file run one after another, in order.
  Future<void> write(String name, Object? value) {
    final text = jsonEncode(value);
    final previous = _writes[name] ?? Future<void>.value();
    return _writes[name] = previous.catchError((_) {}).then((_) async {
      final temp = File('$dir/$name.json.tmp');
      await temp.writeAsString(text, flush: true);
      await temp.rename('$dir/$name.json');
    });
  }
}
