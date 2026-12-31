import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:maifil/app_state.dart';
import 'package:maifil/folder.dart';
import 'package:maifil/main.dart';
import 'package:maifil/player.dart';
import 'package:maifil/stations.dart';
import 'package:maifil/store.dart';
import 'package:maifil/ui/browse.dart';
import 'package:maifil/ui/movies_screen.dart';
import 'package:maifil/ui/quick_scroll.dart';
import 'package:maifil/ui/search_screen.dart';
import 'package:maifil/ui/settings_screen.dart';
import 'package:maifil/ui/setup_screen.dart';
import 'package:maifil/ui/station_songs.dart';
import 'package:maifil/ui/stations_screen.dart';
import 'package:maifil/ui/swipe_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  final stations = parseStations(
    File('assets/stations.json').readAsStringSync(),
  );
  late Directory dir;
  late FakeAccess access;
  late AppState app;
  late Player player;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('maifil_test');
    access = FakeAccess(dir.path);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> start(
    WidgetTester tester, {
    Size size = const Size(360, 740),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = AppState(access: access, store: Store(dir.path), stations: stations);
    await tester.runAsync(app.load);
    player = Player(FakeOutput(), Store(dir.path), (f) => app.folder!.uriOf(f));
    await tester.pumpWidget(
      MaifilApp(key: UniqueKey(), app: app, player: player),
    );
    await tester.pumpAndSettle();
  }

  // File access only makes progress outside the test's own clock.
  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.runAsync(() async {
      await tester.tap(what);
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pumpAndSettle();
  }

  Future<void> openMovies(WidgetTester tester) async {
    await tester.dragUntilVisible(
      find.text('Movies'),
      find.byType(CustomScrollView),
      const Offset(0, -80),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('Movies'));
  }

  /// The letter or number beside the scrollbar, while it is showing.
  String? bubble(WidgetTester tester) => tester
      .widgetList<Text>(
        find.descendant(
          of: find.descendant(
            of: find.byType(QuickScroll),
            matching: find.byType(IgnorePointer),
          ),
          matching: find.byType(Text),
        ),
      )
      .where((t) => t.style?.fontSize == 26)
      .firstOrNull
      ?.data;

  Future<void> setUpFolder(WidgetTester tester) async {
    access.nextPick = cardFolder;
    await tap(tester, find.text('Choose song folder'));
  }

  testWidgets('setup explains a wrong folder and is never shown again', (
    tester,
  ) async {
    await start(tester);
    expect(find.byType(SetupScreen), findsOneWidget);
    access.nextPick = const FolderProblem('Wrong folder');
    await tap(tester, find.text('Choose song folder'));
    expect(find.text('Wrong folder'), findsOneWidget);
    expect(find.byType(SetupScreen), findsOneWidget);

    await setUpFolder(tester);
    expect(find.byType(StationsScreen), findsOneWidget);

    await start(tester);
    expect(find.byType(StationsScreen), findsOneWidget);

    // Not even when the SD card is out.
    access.readable = false;
    await start(tester);
    await tester.runAsync(app.check);
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    access.readable = true;
    await tap(tester, find.text('Try again'));
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('shows that the folder is being checked', (tester) async {
    await start(tester);
    access
      ..nextPick = cardFolder
      ..slow = Completer();
    await tester.runAsync(() => tester.tap(find.text('Choose song folder')));
    await tester.pump();
    expect(find.textContaining('Checking your song folder'), findsOneWidget);
    expect(find.text('Choose song folder'), findsNothing);
    await tester.runAsync(() async {
      access.slow!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump();
    expect(find.byType(StationsScreen), findsOneWidget);
    expect(find.textContaining('Song folder is ready'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('touching the scrollbar strip never plays a song', (
    tester,
  ) async {
    await start(tester);
    await setUpFolder(tester);
    await tap(tester, find.text('Lata Mangeshkar'));
    await tap(tester, find.text('Play'));
    final before = player.current.value;
    final bar = tester.getRect(find.byType(Scrollbar));
    for (final x in [4.0, 20.0, 44.0]) {
      for (var y = 10.0; y < bar.height; y += 40) {
        await tester.tapAt(bar.topRight + Offset(-x, y));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(player.current.value, before);
  });

  testWidgets('settings change the folder and the theme', (tester) async {
    await start(tester);
    await setUpFolder(tester);
    await tap(tester, find.byIcon(Icons.settings_outlined));
    expect(find.text('SD card: Music/Carvaan'), findsOneWidget);

    access.nextPick = const FolderProblem('Wrong folder');
    await tap(tester, find.text('Change song folder'));
    expect(app.folder!.uri, cardFolder.uri);
    access.nextPick = const SongFolder(
      uri: 'content://x/tree/primary%3ACarvaan',
      artistId: 'primary:Carvaan/ARTIST',
      geetmalaId: 'primary:Carvaan/GEETMALA',
    );
    await tap(tester, find.text('Change song folder'));
    expect(find.text('Carvaan'), findsOneWidget);
    expect(access.released, [cardFolder.uri]);

    await tap(tester, find.text('Dark'));
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.dark,
    );
    await start(tester);
    expect(app.theme, ThemeMode.dark);
  });

  testWidgets('phone: a station plays, scrolls and goes back', (tester) async {
    await start(tester);
    await setUpFolder(tester);
    await tap(tester, find.text('Lata Mangeshkar'));
    expect(find.byType(StationScreen), findsOneWidget);
    expect(player.station.value, isNull);
    expect(player.output.playing.value, isFalse);
    await tap(tester, find.text('Play'));
    expect(player.station.value!.name, 'Lata Mangeshkar');
    expect(player.output.playing.value, isTrue);

    final bar = tester.getRect(find.byType(Scrollbar));
    final list = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(Scrollbar),
        matching: find.byType(Scrollable),
      ),
    );
    final grab = await tester.startGesture(bar.topRight + const Offset(-8, 20));
    await tester.pump(const Duration(milliseconds: 200));
    await grab.moveBy(Offset(0, bar.height * 0.4));
    await tester.pump();
    expect(bubble(tester), matches(r'^[J-M]$'));
    await grab.moveBy(Offset(0, bar.height));
    await tester.pump();
    expect(bubble(tester), 'Z');
    await grab.up();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(bubble(tester), isNull);
    expect(list.position.pixels, list.position.maxScrollExtent);
    final last = stations.first.inOrder(alphabetical: true).last;
    await tap(tester, find.text(last.title).last);
    expect(player.current.value, last);

    await tap(
      tester,
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text(player.current.value!.title),
      ),
    );
    expect(find.byType(Slider), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(list.position.pixels, list.position.maxScrollExtent);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(StationScreen), findsNothing);

    // Looking at another station leaves the music alone.
    await tap(tester, find.text('Kishore Kumar'));
    expect(player.current.value, last);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Lata Mangeshkar'));
    expect(player.current.value, last);

    await tap(tester, find.byIcon(Icons.sort));
    await tap(tester, find.text('Songlist order'));
    expect(find.text(stations.first.songs.first.title), findsOneWidget);
    await tester.drag(find.byType(GridView), const Offset(0, -300));
    await tester.pump();
    expect(bubble(tester), matches(r'^\d+$'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
  });

  // Any overflow fails the test by itself.
  for (final (name, size, scale) in [
    ('sideways', const Size(740, 360), 1.0),
    ('with large text', const Size(360, 740), 1.6),
  ]) {
    testWidgets('screens fit on a phone $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, size: size);
      await setUpFolder(tester);
      await openMovies(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Search'));
      await tester.enterText(find.byType(TextField), 'dil');
      await tester.pumpAndSettle();
      final more = find.textContaining(RegExp(r'^Show \d+ more$'));
      await tester.scrollUntilVisible(
        more,
        60,
        scrollable: find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      await tap(tester, more);
      expect(more, findsNothing);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.text('Lata Mangeshkar'),
        find.byType(CustomScrollView),
        const Offset(0, 80),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Lata Mangeshkar'));
      final longest = stations.first.songs.reduce(
        (a, b) =>
            a.title.length + a.about.length >= b.title.length + b.about.length
            ? a
            : b,
      );
      await tester.runAsync(
        () => player.playStation(stations.first, first: longest),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.byType(LinearProgressIndicator).last);
      await tap(tester, find.byType(ListTile).last);
      expect(find.byType(Slider), findsOneWidget);
    });
  }

  testWidgets('phone: movies open, sort and play like stations', (
    tester,
  ) async {
    await start(tester);
    await setUpFolder(tester);
    await openMovies(tester);
    expect(find.byType(MoviesScreen), findsOneWidget);
    expect(player.station.value, isNull);

    await tap(tester, find.byIcon(Icons.sort));
    await tap(tester, find.text('Most songs first'));
    await tap(tester, find.text('Hum Aapke Hain Koun'));
    expect(find.byType(StationScreen), findsOneWidget);
    expect(player.station.value, isNull);
    await tap(tester, find.text('Play'));
    expect(player.station.value!.songs, hasLength(12));

    // From a Lata song, its film opens without changing what plays.
    final lata = stations.first;
    final song = lata.songs.firstWhere((s) => s.film == 'Barsaat');
    await tester.runAsync(() => player.playStation(lata, first: song));
    await tester.pumpAndSettle();
    await tap(tester, find.byType(LinearProgressIndicator).last);
    await tap(tester, find.byType(ListTile).last);
    await tap(tester, find.text('Barsaat'));
    expect(find.widgetWithText(AppBar, 'Barsaat'), findsOneWidget);
    expect(player.station.value, lata);
  });

  testWidgets('tab: films open beside the stations, and back returns', (
    tester,
  ) async {
    await start(tester, size: const Size(1280, 800));
    await setUpFolder(tester);
    await openMovies(tester);
    await tap(tester, find.text(app.movies.first.name));
    expect(player.station.value, isNull);
    expect(
      tester.widget<StationSongs>(find.byType(StationSongs)).station,
      app.movies.first,
    );
    expect(find.byType(StationSongs), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(Movies), findsOneWidget);
    expect(find.byType(StationsScreen), findsOneWidget);
  });

  for (final width in [360.0, 700.0, 1280.0]) {
    testWidgets('two equal columns at width ${width.round()}', (tester) async {
      await start(tester, size: Size(width, 800));
      await setUpFolder(tester);
      List<Rect> check(Type list) {
        final items = find.descendant(
          of: find.byType(list),
          matching: find.byType(BrowseItem),
        );
        final all = [
          for (final e in items.evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        for (final item in all) {
          expect(item.width, moreOrLessEquals(all.first.width));
          expect(item.height, moreOrLessEquals(all.first.height));
        }
        expect({for (final item in all) item.left.round()}, hasLength(2));
        return all;
      }

      final home = check(CustomScrollView);
      await tap(tester, find.text('Lata Mangeshkar').first);
      expect(check(BrowseList).first.height, home.first.height);
    });
  }

  testWidgets('shuffle is a switch, and off means in order', (tester) async {
    await start(tester);
    await setUpFolder(tester);
    await tap(tester, find.text('Lata Mangeshkar'));
    await tap(tester, find.text('Shuffle off'));
    expect(player.shuffle.value, isTrue);
    expect(player.current.value, isNull);
    await tap(tester, find.text('Play'));
    expect(player.shuffle.value, isTrue);

    // Turning it off keeps the song, and the next one follows it in the list.
    final song = player.current.value!;
    await tap(tester, find.text('Shuffle on'));
    expect(find.text('Shuffle off'), findsOneWidget);
    expect(player.current.value, song);
    await tap(tester, find.byTooltip('Next'));
    final songs = stations.first.inOrder(alphabetical: true);
    expect(
      player.current.value,
      songs[(songs.indexOf(song) + 1) % songs.length],
    );

    await tap(tester, find.text('Play'));
    expect(player.current.value, songs.first);
  });

  testWidgets('swiping changes the song and the volume', (tester) async {
    await start(tester);
    await setUpFolder(tester);
    await tap(tester, find.text('Lata Mangeshkar'));
    await tap(tester, find.text('Play'));
    final songs = stations.first.inOrder(alphabetical: true);
    final output = player.output as FakeOutput;

    Future<void> swipe(Finder on, Offset by) async {
      await tester.runAsync(() async {
        await tester.drag(on, by);
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      await tester.pumpAndSettle();
    }

    Future<void> check(Finder on) async {
      expect(player.current.value, songs[0]);
      await swipe(on, const Offset(-150, 0));
      expect(player.current.value, songs[1]);
      // Goes back even when well into the song.
      output.position.value = const Duration(minutes: 1);
      await swipe(on, const Offset(150, 0));
      expect(player.current.value, songs[0]);
      await swipe(on, const Offset(-40, 0));
      expect(player.current.value, songs[0]);

      output.volume = 0;
      await swipe(on, const Offset(0, -120));
      expect(output.volume, greaterThan(2));
      await swipe(on, const Offset(0, 120));
      expect(output.volume, 0);
      expect(player.current.value, songs[0]);
    }

    await check(find.byType(ListTile));
    expect(find.byType(Slider), findsNothing);
    await tap(tester, find.byType(ListTile));
    expect(find.byType(Slider), findsOneWidget);
    await check(find.byType(SwipeControls));
  });

  testWidgets('phone: search plays a song, and opens a film', (tester) async {
    await start(tester);
    await setUpFolder(tester);
    await tap(tester, find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'lag ja gale');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Lag Ja Gale Se Phir'));
    expect(player.current.value!.title, 'Lag Ja Gale Se Phir');
    expect(player.station.value!.name, 'Lata Mangeshkar');
    expect(find.byType(SearchScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'aradhana');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Aradhana').first);
    expect(find.widgetWithText(AppBar, 'Aradhana'), findsOneWidget);
    expect(player.station.value!.name, 'Lata Mangeshkar');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'xxxxqq');
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing found'), findsOneWidget);
  });

  testWidgets('tab: a station found opens beside the others', (tester) async {
    await start(tester, size: const Size(1280, 800));
    await setUpFolder(tester);
    await tap(tester, find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'mukesh');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Mukesh').first);
    expect(find.byType(SearchScreen), findsNothing);
    expect(find.byType(StationSongs), findsOneWidget);
    expect(
      tester.widget<StationSongs>(find.byType(StationSongs)).station.name,
      'Mukesh',
    );
    expect(player.station.value, isNull);
  });

  testWidgets('tab: songs appear beside the stations', (tester) async {
    await start(tester, size: const Size(1280, 800));
    await setUpFolder(tester);
    await tap(tester, find.text('Mukesh'));
    expect(find.byType(StationScreen), findsNothing);
    expect(find.byType(StationSongs), findsOneWidget);
    expect(find.text('Kishore Kumar'), findsOneWidget);
    expect(
      tester.widget<StationSongs>(find.byType(StationSongs)).station.name,
      'Mukesh',
    );
    expect(player.station.value, isNull);
  });
}
