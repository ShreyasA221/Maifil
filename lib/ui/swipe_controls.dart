import 'package:material_ui/material_ui.dart';

import 'scope.dart';

/// Swiping left or right changes the song, and up or down the phone's volume.
class SwipeControls extends StatefulWidget {
  const SwipeControls({super.key, required this.child});

  final Widget child;

  @override
  State<SwipeControls> createState() => _SwipeControlsState();
}

class _SwipeControlsState extends State<SwipeControls> {
  /// How far to move for a song, and for one step of volume.
  static const _song = 70.0;
  static const _step = 22.0;

  double _across = 0;
  double _up = 0;
  bool _dragging = false;

  void _release([double speed = 0]) {
    final player = Scope.of(context).player;
    final across = _across;
    setState(() {
      _across = 0;
      _dragging = false;
    });
    // A quick flick counts too, unless it was on its way back.
    final flicked = speed.abs() > 500 && speed * across > 0;
    if (across.abs() < _song && !flicked) return;
    across < 0 ? player.next() : player.previousSong();
  }

  void _volume(DragUpdateDetails drag) {
    _up -= drag.delta.dy;
    final steps = (_up / _step).truncate();
    if (steps == 0) return;
    _up -= steps * _step;
    Scope.of(context).player.output.changeVolume(steps);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onHorizontalDragStart: (_) => _dragging = true,
    onHorizontalDragUpdate: (d) => setState(() => _across += d.delta.dx),
    onHorizontalDragEnd: (d) => _release(d.primaryVelocity ?? 0),
    onHorizontalDragCancel: () => setState(() {
      _across = 0;
      _dragging = false;
    }),
    onVerticalDragStart: (_) => _up = 0,
    onVerticalDragUpdate: _volume,
    child: AnimatedContainer(
      duration: _dragging ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(_across * 0.6, 0, 0),
      child: widget.child,
    ),
  );
}
