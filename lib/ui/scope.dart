import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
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

void open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

String songCount(int n) => n == 1 ? '1 song' : '$n songs';
