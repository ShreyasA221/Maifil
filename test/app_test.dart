import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:maifil/app_state.dart';
import 'package:maifil/core/catalogue.dart';
import 'package:maifil/core/library.dart';
import 'package:maifil/device.dart';
import 'package:maifil/main.dart';
import 'package:maifil/player.dart';
import 'package:maifil/store.dart';
import 'package:maifil/ui/edit_screen.dart';
import 'package:maifil/ui/home_screen.dart';
import 'package:maifil/ui/library_screen.dart';
import 'package:maifil/ui/song_list_screen.dart';
import 'package:material_ui/material_ui.dart';

class FakeDevice implements Device {
  FakeDevice(this.dir, this.folders);

  final String dir;
  final Map<String, List<LibraryFile>> folders;
  String? nextPick;
  bool cardRemoved = false;

  @override
  Future<String> dataDir() async => dir;
  @override
  Future<({String uri, String name})?> pickFolder() async =>
      nextPick == null ? null : (uri: nextPick!, name: nextPick!);
  @override
  Future<List<LibraryFile>> listAudio(String uri) async =>
      cardRemoved ? throw const FileSystemException('gone') : folders[uri]!;
  @override
  Future<List<FileInfo>> readInfo(List<String> uris) async => [
    for (final uri in uris)
      FileInfo(length: Duration(seconds: uri.hashCode.abs() % 100000)),
  ];
}

class FakeOutput implements AudioOutput {
  final broken = <String>{};
  final loaded = <String>[];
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
    if (broken.contains(uri)) throw Exception('broken');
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
}

LibraryFile file(String path) =>
    LibraryFile(path: path, uri: 'content://$path', size: 1, modified: 1);

Song song(String name, {String? spare}) => Song(
  key: name,
  path: name,
  uri: name,
  spareUri: spare,
  details: SongDetails(title: name),
);

void main() {
  final catalogueJson = File('assets/catalogue.json').readAsStringSync();
  late Directory dir;
  late FakeDevice device;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('maifil_test');
    final entries = Catalogue.parse(catalogueJson).entries;
    List<LibraryFile> filesOf(SongSet set) => [
      for (final e in entries)
        if (e.set == set)
          for (final f in e.files) file(f),
    ];
    device = FakeDevice(dir.path, {
      'Carvaan': filesOf(SongSet.carvaan),
      'My songs': filesOf(SongSet.personal),
    });
  });
  tearDown(() => dir.deleteSync(recursive: true));

  AppState newApp() => AppState(
    device: device,
    store: Store(dir.path),
    catalogueJson: catalogueJson,
  );

  Future<void> add(AppState app, String folder) async {
    device.nextPick = folder;
    await app.addFolder();
    while (app.libraries.last.progress != null) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test(
    'each picked folder is a separate library, kept after restart',
    () async {
      final app = newApp();
      await app.start();
      await add(app, 'Carvaan');
      await add(app, 'My songs');
      await add(app, 'Carvaan');
      expect([for (final l in app.libraries) l.name], ['Carvaan', 'My songs']);
      expect(app.libraries[1].songs, hasLength(1032));

      final favourite = app.libraries[1].songs.first;
      app.toggleFavourite(favourite);
      await app.correct(
        favourite,
        const SongDetails(title: 'Edited', film: 'F', lang: 'hi'),
      );

      device.cardRemoved = true;
      final again = newApp();
      await again.start();
      await again.rescanAll();
      final mine = again.libraries[1];
      expect(mine.problem, isNotNull);
      expect(
        mine.songs,
        hasLength(1032),
        reason: 'a missing card loses nothing',
      );
      final same = mine.songs.singleWhere((s) => s.key == favourite.key);
      expect(same.details.title, 'Edited');
      expect(again.isFavourite(same), isTrue);
    },
  );

  group('player', () {
    late FakeOutput out;
    late Player player;
    setUp(() {
      out = FakeOutput();
      player = Player(out, Store(dir.path), random: Random(1));
    });
    // Lets queued saves finish before the folder is deleted.
    tearDown(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    final list = [for (final n in 'abcde'.split('')) song(n)];

    Future<void> end() async {
      out.ended.add(null);
      await pumpEventQueue();
    }

    test('goes through the list and stops at the end', () async {
      await player.playList(list, first: list[3]);
      await end();
      expect(player.current.value!.key, 'e');
      await end();
      expect(player.current.value!.key, 'e');
      expect(out.playing.value, isFalse);
    });

    test('shuffle plays every song once', () async {
      await player.playList(list, shuffled: true);
      for (var i = 0; i < 4; i++) {
        await end();
      }
      expect(out.loaded.toSet(), hasLength(5));
    });

    test('repeats one song', () async {
      await player.playList(list, first: list[1]);
      player
        ..cycleRepeat()
        ..cycleRepeat();
      await end();
      expect(player.current.value!.key, 'b');
      expect(out.playing.value, isTrue);
    });

    test('uses the spare copy, then skips what will not open', () async {
      out.broken.addAll(['a', 'b']);
      await player.playList([song('a', spare: 'a2'), song('b'), song('c')]);
      expect(out.loaded, ['a2']);
      await player.next();
      expect(player.current.value!.key, 'c');
      expect(player.message.value, contains('b'));
    });

    test('resumes the last song and position', () async {
      await player.playList(list, first: list[2]);
      out.position.value = const Duration(seconds: 42);
      await player.toggle();
      await Future<void>.delayed(const Duration(milliseconds: 200));

      final out2 = FakeOutput();
      final later = Player(out2, Store(dir.path));
      await later.restore(list);
      expect(later.current.value!.key, 'c');
      expect(out2.position.value, const Duration(seconds: 42));
      expect(out2.playing.value, isFalse);
      await later.next();
      expect(later.current.value!.key, 'd');
    });
  });

  for (final (name, size) in [
    ('phone', const Size(360, 740)),
    ('tab', const Size(1280, 800)),
  ]) {
    testWidgets('screens, back and scrollbar on a $name', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final app = newApp();
      final player = Player(FakeOutput(), Store(dir.path));
      await tester.runAsync(() async {
        await app.start();
        await add(app, 'Carvaan');
        await add(app, 'My songs');
      });
      await tester.pumpWidget(MaifilApp(app: app, player: player));
      await tester.pumpAndSettle();
      expect(find.text('Carvaan'), findsOneWidget);
      expect(find.text('My songs'), findsOneWidget);

      await tester.tap(find.text('Carvaan'));
      await tester.pumpAndSettle();
      expect(find.text('Hindi'), findsOneWidget);
      expect(find.text('Marathi'), findsNothing);
      await tester.tap(find.text('Songs'));
      await tester.pumpAndSettle();
      expect(find.text('Hindi songs'), findsOneWidget);

      // Dragging the scrollbar to the bottom reaches the end of 3,754 songs.
      final bar = tester.getRect(find.byType(Scrollbar));
      final list = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(Scrollbar),
          matching: find.byType(Scrollable),
        ),
      );
      final grab = await tester.startGesture(
        bar.topRight + const Offset(-8, 20),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await grab.moveBy(Offset(0, bar.height));
      await tester.pumpAndSettle();
      await grab.up();
      await tester.pumpAndSettle();
      expect(list.position.pixels, list.position.maxScrollExtent);
      expect(list.position.maxScrollExtent, greaterThan(200000));

      // Play a song, open it, and come back step by step.
      await tester.runAsync(() async {
        await tester.tapAt(bar.center);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(player.current.value, isNotNull);
      await tester.tap(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.text(player.current.value!.details.title),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SongListScreen), findsOneWidget);
      expect(
        list.position.pixels,
        greaterThan(200000),
        reason: 'back keeps the place in the list',
      );

      await tester.longPressAt(bar.center);
      await tester.pumpAndSettle();
      expect(find.byType(EditScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'pyaar hua iqraar');
      await tester.pumpAndSettle();
      expect(find.text('Pyar Hua Iqrar Hua'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
    });
  }
}
