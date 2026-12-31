import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'quick_scroll.dart';
import 'scope.dart';

/// Big tiles, small tiles or a list. One choice for the whole app.
class ViewButton extends StatelessWidget {
  const ViewButton({super.key});

  static const _views = {
    BrowseView.big: (Icons.grid_view, 'Big tiles'),
    BrowseView.small: (Icons.apps, 'Small tiles'),
    BrowseView.list: (Icons.view_list, 'List'),
  };

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => PopupMenuButton<BrowseView>(
        tooltip: 'View',
        icon: Icon(_views[app.view]!.$1),
        initialValue: app.view,
        onSelected: app.setView,
        itemBuilder: (_) => [
          for (final MapEntry(key: view, value: (icon, name)) in _views.entries)
            PopupMenuItem(
              value: view,
              child: Row(
                children: [Icon(icon), const SizedBox(width: 12), Text(name)],
              ),
            ),
        ],
      ),
    );
  }
}

/// How many tiles fit side by side in [width].
int columnsFor(BrowseView view, double width) => switch (view) {
  BrowseView.big => max(2, (width / 190).round()),
  BrowseView.small => max(3, (width / 125).round()),
  BrowseView.list => 1,
};

/// A long run of tiles or rows with the draggable scrollbar.
class BrowseGrid extends StatefulWidget {
  const BrowseGrid({
    super.key,
    required this.storageId,
    required this.count,
    required this.labelAt,
    required this.itemBuilder,
  });

  /// Tells lists apart, so each comes back to where it was. A new id, as
  /// after sorting, starts from the top.
  final String storageId;
  final int count;

  /// What the bubble beside the scrollbar says at an item.
  final String Function(int index) labelAt;
  final Widget Function(BuildContext context, int index, BrowseView view)
  itemBuilder;

  @override
  State<BrowseGrid> createState() => _BrowseGridState();
}

class _BrowseGridState extends State<BrowseGrid> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = Scope.of(context).app;
    final text = MediaQuery.textScalerOf(context);
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => QuickScroll(
        controller: _scroll,
        labelAt: (at) => widget.labelAt((at * (widget.count - 1)).round()),
        child: LayoutBuilder(
          builder: (context, box) {
            final view = app.view;
            final list = view == BrowseView.list;
            final gap = switch (view) {
              BrowseView.big => 16.0,
              BrowseView.small => 8.0,
              BrowseView.list => 0.0,
            };
            // The scrollbar has an empty strip to itself, wide enough that a
            // thumb reaching for it never lands on a song.
            final left = list ? 0.0 : 16.0;
            final width = box.maxWidth - left - QuickScroll.strip;
            final columns = columnsFor(view, width);
            final tile = (width - gap * (columns - 1)) / columns;
            return GridView.builder(
              key: PageStorageKey('${widget.storageId}/${view.name}'),
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(left, 4, QuickScroll.strip, 20),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: gap,
                mainAxisSpacing: gap,
                mainAxisExtent: switch (view) {
                  BrowseView.big => tile * 0.85 + 26 + text.scale(58),
                  BrowseView.small => 64 + 14 + text.scale(48),
                  BrowseView.list => 24 + text.scale(44),
                },
              ),
              itemCount: widget.count,
              itemBuilder: (context, i) => widget.itemBuilder(context, i, view),
            );
          },
        ),
      ),
    );
  }
}

/// A song or a film, as a tile or a row.
class BrowseTile extends StatelessWidget {
  const BrowseTile({
    super.key,
    required this.view,
    required this.art,
    required this.title,
    required this.subtitle,
    required this.marked,
    required this.onTap,
  });

  final BrowseView view;

  /// Given a corner radius, as tiles and rows round it differently.
  final Widget Function(double radius) art;
  final String title;
  final String subtitle;

  /// Whether this is what is playing.
  final bool marked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final ink = marked ? colors.onSecondaryContainer : colors.onSurface;
    final big = view == BrowseView.big;
    final list = view == BrowseView.list;

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: list
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: list ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: switch (view) {
              BrowseView.big => 15,
              BrowseView.small => 12.5,
              BrowseView.list => 16,
            },
            height: 1.25,
            fontWeight: list && !marked ? null : FontWeight.w500,
            color: ink,
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: view == BrowseView.small ? 11 : 13,
              height: 1.4,
              color: marked ? ink : colors.onSurfaceVariant,
            ),
          ),
      ],
    );

    return Material(
      color: marked ? colors.secondaryContainer : colors.surface,
      borderRadius: list ? null : BorderRadius.circular(big ? 16 : 12),
      clipBehavior: list ? Clip.none : Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: list
            ? Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Row(
                  children: [
                    SizedBox.square(dimension: 48, child: art(8)),
                    const SizedBox(width: 14),
                    Expanded(child: text),
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: art(0)),
                  Container(
                    height: big ? 26 + scaler.scale(58) : 14 + scaler.scale(48),
                    padding: big
                        ? const EdgeInsets.fromLTRB(14, 12, 14, 8)
                        : const EdgeInsets.fromLTRB(8, 7, 8, 5),
                    child: text,
                  ),
                ],
              ),
      ),
    );
  }
}
