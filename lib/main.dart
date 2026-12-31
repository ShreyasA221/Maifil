import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'device.dart';
import 'player.dart';
import 'store.dart';
import 'theme.dart';
import 'ui/home_screen.dart';
import 'ui/scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final device = AndroidDevice();
  final store = Store(await device.dataDir());
  final app = AppState(
    device: device,
    store: store,
    catalogueJson: await rootBundle.loadString('assets/catalogue.json'),
  );
  final output = JustAudioOutput();
  final player = Player(output, store);
  await MediaControls.attach(player, output);
  runApp(MaifilApp(app: app, player: player));

  await app.start();
  await player.restore(app.libraries.expand((l) => l.songs));
  await app.rescanAll();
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
  late final _lifecycle = AppLifecycleListener(
    onHide: widget.player.savePosition,
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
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
    child: MaterialApp(
      title: 'Maifil',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messenger,
      theme: maifilTheme(Brightness.light),
      darkTheme: maifilTheme(Brightness.dark),
      home: const HomeScreen(),
    ),
  );
}
