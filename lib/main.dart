import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'folder.dart';
import 'player.dart';
import 'stations.dart';
import 'store.dart';
import 'theme.dart';
import 'ui/scope.dart';
import 'ui/setup_screen.dart';
import 'ui/stations_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final access = AndroidFolderAccess();
  final store = Store(await access.dataDir());
  final app = AppState(
    access: access,
    store: store,
    stations: parseStations(
      await rootBundle.loadString('assets/stations.json'),
    ),
  );
  await app.load();
  final output = JustAudioOutput();
  final player = Player(output, store, (file) => app.folder!.uriOf(file))
    ..onTrouble = app.check;
  await MediaControls.attach(player, output);
  runApp(MaifilApp(app: app, player: player));

  if (app.folder != null) {
    await app.check();
    await player.restore([...app.stations, ...app.movies]);
  }
}

class MaifilApp extends StatefulWidget {
  const MaifilApp({super.key, required this.app, required this.player});

  final AppState app;
  final Player player;

  @override
  State<MaifilApp> createState() => _MaifilAppState();
}

class _MaifilAppState extends State<MaifilApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: widget.player.savePosition);
    widget.player.message.addListener(_showMessage);
  }

  @override
  void dispose() {
    widget.player.message.removeListener(_showMessage);
    _lifecycle.dispose();
    super.dispose();
  }

  void _showMessage() {
    final text = widget.player.message.value;
    if (text == null) return;
    widget.player.message.value = null;
    _messenger.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => Scope(
    app: widget.app,
    player: widget.player,
    child: ListenableBuilder(
      listenable: widget.app,
      builder: (context, _) => MaterialApp(
        title: 'Maifil',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messenger,
        theme: maifilTheme(Brightness.light),
        darkTheme: maifilTheme(Brightness.dark),
        themeMode: widget.app.theme,
        home: widget.app.folder == null
            ? const SetupScreen()
            : const StationsScreen(),
      ),
    ),
  );
}
