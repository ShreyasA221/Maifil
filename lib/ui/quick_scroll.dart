import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// An always visible scrollbar that can be dragged to any point. While the
/// list moves, a bubble beside the thumb shows where it has reached.
class QuickScroll extends StatefulWidget {
  const QuickScroll({
    super.key,
    required this.controller,
    required this.labelAt,
    required this.child,
  });

  /// Room to leave free of anything that can be tapped.
  static const strip = 48.0;

  final ScrollController controller;

  /// The label for a point in the list, from 0 at the top to 1 at the end.
  final String Function(double fraction) labelAt;
  final Widget child;

  @override
  State<QuickScroll> createState() => _QuickScrollState();
}

class _QuickScrollState extends State<QuickScroll> {
  static const _bubble = 60.0;

  bool _moving = false;
  Timer? _hide;

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  bool _scrolled(ScrollNotification n) {
    if (n is ScrollUpdateNotification) {
      if (!_moving) setState(() => _moving = true);
      _hide?.cancel();
      _hide = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _moving = false);
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final minThumb = ScrollbarTheme.of(context).minThumbLength ?? 48;
    return NotificationListener<ScrollNotification>(
      onNotification: _scrolled,
      child: Stack(
        children: [
          Scrollbar(controller: widget.controller, child: widget.child),
          if (_moving)
            Positioned.fill(
              child: IgnorePointer(
                child: ListenableBuilder(
                  listenable: widget.controller,
                  builder: (context, _) {
                    final p = widget.controller.position;
                    if (p.maxScrollExtent <= 0) return const SizedBox.shrink();
                    final at = (p.pixels / p.maxScrollExtent).clamp(0.0, 1.0);
                    final view = p.viewportDimension;
                    final thumb = max(
                      minThumb,
                      view * view / (view + p.maxScrollExtent),
                    );
                    final middle = at * (view - thumb) + thumb / 2;
                    return Align(
                      alignment: Alignment.topRight,
                      child: Container(
                        height: _bubble,
                        constraints: const BoxConstraints(minWidth: _bubble),
                        margin: EdgeInsets.only(
                          top: max(0, middle - _bubble / 2),
                          right: QuickScroll.strip + 4,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(_bubble / 2),
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            widget.labelAt(at),
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w500,
                              color: colors.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
