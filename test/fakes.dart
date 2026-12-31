import 'dart:async';
import 'dart:typed_data';

import 'package:maifil/folder.dart';
import 'package:maifil/player.dart';
import 'package:material_ui/material_ui.dart';

const cardFolder = SongFolder(
  uri: 'content://com.android.externalstorage.documents/tree/1A2B-3C4D%3AMusic%2FCarvaan',
  artistId: '1A2B-3C4D:Music/Carvaan/ARTIST',
  geetmalaId: '1A2B-3C4D:Music/Carvaan/GEETMALA',
);

class FakeAccess implements FolderAccess {
  FakeAccess(this.dir);

  final String dir;
  Object? nextPick;

  /// Holds the picker's answer back, as a slow phone would.
  Completer<void>? slow;
  bool readable = true;
  final released = <String>[];

  @override
  Future<String> dataDir() async => dir;
  @override
  Future<SongFolder?> pick() async {
    await slow?.future;
    final pick = nextPick;
    if (pick is FolderProblem) throw pick;
    return pick as SongFolder?;
  }

  @override
  Future<bool> canRead(SongFolder folder) async => readable;
  @override
  Future<Uint8List?> cover(String uri) async => null;
  @override
  Future<void> release(SongFolder folder) async => released.add(folder.uri);
}

class FakeOutput implements AudioOutput {
  final broken = <String>{};
  bool allBroken = false;
  final loaded = <String>[];
  int volume = 0;
  final ended = StreamController<void>.broadcast();

  @override
  final ValueNotifier<bool> playing = ValueNotifier(false);
  @override
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<Duration> length = ValueNotifier(Duration.zero);
  @override
  Stream<void> get finished => ended.stream;
  @override
  Future<void> load(String uri, Duration at) async {
    if (allBroken || broken.contains(uri)) throw Exception('broken');
    loaded.add(uri);
    position.value = at;
    length.value = const Duration(minutes: 3);
  }

  @override
  Future<void> play() async => playing.value = true;
  @override
  Future<void> pause() async => playing.value = false;
  @override
  Future<void> seek(Duration to) async => position.value = to;
  @override
  Future<void> changeVolume(int steps) async => volume += steps;
}
