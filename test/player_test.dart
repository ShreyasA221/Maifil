import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:maifil/player.dart';
import 'package:maifil/stations.dart';
import 'package:maifil/store.dart';

import 'fakes.dart';

Song song(String name, {String? alt}) =>
    Song(file: name, title: name, altFile: alt);

void main() {
  late Directory dir;
  late FakeOutput out;
  late Player player;
  final station = Station(
    name: 'S',
    group: 'G',
    songs: [for (final n in 'abcde'.split('')) song(n)],
  );

  Future<void> saved() =>
      Future<void>.delayed(const Duration(milliseconds: 200));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('maifil_test');
    out = FakeOutput();
    player = Player(out, Store(dir.path), (f) => f, random: Random(1));
  });
  tearDown(() async {
    await saved();
    dir.deleteSync(recursive: true);
  });

  Future<void> end() async {
    out.ended.add(null);
    await pumpEventQueue();
  }

  test('goes through the station and stops at the end', () async {
    await player.playStation(station, first: station.songs[3]);
    await end();
    expect(player.current.value!.file, 'e');
    await end();
    expect(player.current.value!.file, 'e');
    expect(out.playing.value, isFalse);
  });

  test('next and previous stay within the station', () async {
    await player.playStation(station);
    await player.previous();
    expect(player.current.value!.file, 'e');
    await player.next();
    expect(player.current.value!.file, 'a');
  });

  test('plays A to Z or in songlist order, as shown', () async {
    final mixed = Station(
      name: 'S',
      group: 'G',
      songs: [song('c'), song('A'), song('b')],
    );
    await player.playStation(mixed);
    expect(player.current.value!.file, 'A');
    await player.next();
    expect(player.current.value!.file, 'b');
    player.setAlphabetical(false);
    expect(player.current.value!.file, 'b');
    await player.next();
    expect(player.current.value!.file, 'c');
  });

  test('shuffle plays every song once', () async {
    player.toggleShuffle();
    await player.playStation(station);
    for (var i = 0; i < 4; i++) {
      await end();
    }
    expect(out.loaded.toSet(), hasLength(5));
  });

  test('repeats one song', () async {
    await player.playStation(station, first: station.songs[1]);
    player
      ..cycleRepeat()
      ..cycleRepeat();
    await end();
    expect(player.current.value!.file, 'b');
    expect(out.playing.value, isTrue);
  });

  test('tries the other name, then skips what will not open', () async {
    out.broken.addAll(['a', 'b']);
    await player.playStation(
      Station(
        name: 'S',
        group: 'G',
        songs: [
          song('a', alt: 'a2'),
          song('b'),
          song('c'),
        ],
      ),
    );
    expect(out.loaded, ['a2']);
    await player.next();
    expect(player.current.value!.file, 'c');
    expect(player.message.value, contains('b'));
  });

  test('gives up after three failures and asks to check the folder', () async {
    var asked = 0;
    out.allBroken = true;
    player.onTrouble = () => asked++;
    await player.playStation(station);
    expect(player.current.value!.file, 'c');
    expect(asked, 1);
  });

  group('after a restart', () {
    setUp(() async {
      await player.playStation(station, first: station.songs[2]);
      out.position.value = const Duration(seconds: 42);
      await player.toggle();
      await saved();
    });

    test('offers the last song and position without playing', () async {
      final out2 = FakeOutput();
      final later = Player(out2, Store(dir.path), (f) => f);
      await later.restore([station]);
      expect(later.station.value, station);
      expect(later.current.value!.file, 'c');
      expect(out2.position.value, const Duration(seconds: 42));
      expect(out2.playing.value, isFalse);
      await later.next();
      expect(later.current.value!.file, 'd');
    });

    test('keeps the position while the SD card is out', () async {
      final out2 = FakeOutput()..allBroken = true;
      final later = Player(out2, Store(dir.path), (f) => f);
      await later.restore([station]);
      expect(later.current.value!.file, 'c');
      out2.allBroken = false;
      await later.toggle();
      expect(out2.position.value, const Duration(seconds: 42));
      expect(out2.playing.value, isTrue);
    });
  });
}
