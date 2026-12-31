import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../folder.dart';
import '../player.dart';

/// Gives every screen the app state and the player.
class Scope extends InheritedWidget {
  const Scope({
    super.key,
    required this.app,
    required this.player,
    required super.child,
  });

  final AppState app;
  final Player player;

  static Scope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Scope>()!;

  @override
  bool updateShouldNotify(Scope old) => app != old.app || player != old.player;
}

/// Wide enough to show stations beside the songs.
bool isTab(BuildContext context) => MediaQuery.sizeOf(context).width >= 840;

void open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

String songCount(int n) => n == 1 ? '1 song' : '$n songs';

/// Opens the folder picker, and explains when the choice was wrong.
Future<void> chooseFolder(BuildContext context) async {
  final app = Scope.of(context).app;
  final messenger = ScaffoldMessenger.of(context);
  try {
    if (await app.pickFolder()) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Song folder is ready. Tap a station to play.'),
          ),
        );
    }
  } on FolderProblem catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(e.message),
          duration: const Duration(seconds: 8),
        ),
      );
  }
}
