import 'package:flutter/services.dart';

/// The chosen song folder. Android names every file by a document id, and a
/// file's id is its folder's id followed by its name.
class SongFolder {
  const SongFolder({
    required this.uri,
    required this.artistId,
    required this.geetmalaId,
  });

  factory SongFolder.fromJson(Map<String, dynamic> j) => SongFolder(
    uri: j['uri'] as String,
    artistId: j['artistId'] as String,
    geetmalaId: j['geetmalaId'] as String,
  );

  final String uri;
  final String artistId;
  final String geetmalaId;

  Map<String, dynamic> toJson() => {
    'uri': uri,
    'artistId': artistId,
    'geetmalaId': geetmalaId,
  };

  /// Where to play [file], such as `ARTIST/40000031Chupchup.mp3`, from.
  String uriOf(String file) {
    final slash = file.indexOf('/');
    final folder = file.substring(0, slash) == 'ARTIST' ? artistId : geetmalaId;
    final id = Uri.encodeComponent('$folder/${file.substring(slash + 1)}');
    return '$uri/document/$id';
  }

  /// A readable name, such as `Music/Carvaan`.
  String get name {
    final id = Uri.decodeComponent(uri.split('/tree/').last);
    final path = id.substring(id.indexOf(':') + 1);
    final internal = id.startsWith('primary:');
    if (path.isEmpty) return internal ? 'Internal storage' : 'SD card';
    return internal ? path : 'SD card: $path';
  }
}

/// Shown to the user as it is.
class FolderProblem implements Exception {
  const FolderProblem(this.message);

  final String message;
}

/// Folder access. Replaced by a fake in tests.
abstract interface class FolderAccess {
  Future<String> dataDir();

  /// Null when the picker is closed without choosing. Throws [FolderProblem]
  /// when the folder is not the song folder.
  Future<SongFolder?> pick();

  /// Whether the folder can be read right now.
  Future<bool> canRead(SongFolder folder);

  /// The cover picture inside a song file, or null without one.
  Future<Uint8List?> cover(String uri);

  /// Gives up access to a folder that is no longer used.
  Future<void> release(SongFolder folder);
}

class AndroidFolderAccess implements FolderAccess {
  static const _channel = MethodChannel('maifil/folder');

  @override
  Future<String> dataDir() async =>
      (await _channel.invokeMethod<String>('dataDir'))!;

  @override
  Future<SongFolder?> pick() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>('pick');
      return r == null ? null : SongFolder.fromJson(r);
    } on PlatformException catch (e) {
      throw FolderProblem(switch (e.code) {
        'missing' => 'That folder does not contain ARTIST and GEETMALA. Choose the folder that holds both.',
        'unsupported' => 'Songs cannot be played from there. In the folder picker, open the phone\'s storage or the SD card from the side menu and choose the folder there.',
        _ => 'Could not open that folder. Try again.',
      });
    }
  }

  @override
  Future<bool> canRead(SongFolder folder) async =>
      await _channel.invokeMethod<bool>('canRead', folder.uri) ?? false;

  @override
  Future<Uint8List?> cover(String uri) =>
      _channel.invokeMethod<Uint8List>('cover', uri);

  @override
  Future<void> release(SongFolder folder) =>
      _channel.invokeMethod('release', folder.uri);
}
