import 'package:flutter/services.dart';

import 'core/library.dart';

/// What the app needs from Android. Replaced by a fake in tests.
abstract interface class Device {
  /// The app's private folder.
  Future<String> dataDir();

  /// Null when the picker is closed without choosing.
  Future<({String uri, String name})?> pickFolder();

  /// Throws when the folder cannot be read, for example without its SD card.
  Future<List<LibraryFile>> listAudio(String folderUri);

  /// Tags and length of each file, in the same order.
  Future<List<FileInfo>> readInfo(List<String> uris);
}

class AndroidDevice implements Device {
  static const _channel = MethodChannel('maifil/device');

  @override
  Future<String> dataDir() async =>
      (await _channel.invokeMethod<String>('dataDir'))!;

  @override
  Future<({String uri, String name})?> pickFolder() async {
    final r = await _channel.invokeMapMethod<String, String>('pickFolder');
    return r == null ? null : (uri: r['uri']!, name: r['name']!);
  }

  @override
  Future<List<LibraryFile>> listAudio(String folderUri) async {
    final r = await _channel.invokeListMethod<Map>('listAudio', folderUri);
    return [for (final m in r!) LibraryFile.fromJson(m.cast())];
  }

  @override
  Future<List<FileInfo>> readInfo(List<String> uris) async {
    final r = await _channel.invokeListMethod<Map>('readInfo', uris);
    return [for (final m in r!) FileInfo.fromJson(m.cast())];
  }
}
