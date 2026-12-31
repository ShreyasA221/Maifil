import 'package:material_ui/material_ui.dart';

/// A long list with an always visible scrollbar that can be dragged straight
/// to any point. Rows share one height, so jumping is instant at any length.
class QuickScrollList extends StatefulWidget {
  const QuickScrollList({
    super.key,
    required this.itemCount,
    required this.itemHeight,
    required this.itemBuilder,
  });

  final int itemCount;

  /// Before the system text size is applied.
  final double itemHeight;
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<QuickScrollList> createState() => _QuickScrollListState();
}

class _QuickScrollListState extends State<QuickScrollList> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: _controller,
    child: ListView.builder(
      controller: _controller,
      // Keeps row buttons clear of the scrollbar.
      padding: const EdgeInsets.only(right: 20),
      itemCount: widget.itemCount,
      itemExtent: MediaQuery.textScalerOf(context).scale(widget.itemHeight),
      itemBuilder: widget.itemBuilder,
    ),
  );
}
