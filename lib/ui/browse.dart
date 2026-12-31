import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'quick_scroll.dart';

/// Space at the edges of a list.
const browseEdge = 8.0;

/// The one layout for stations, films and songs: a list in two equal columns on
/// a phone, and two more for each further phone's width.
SliverGridDelegate browseColumns(BuildContext context, double width) =>
    SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2 * max(1, (width / 400).round()),
      crossAxisSpacing: 6,
      mainAxisSpacing: 6,
      mainAxisExtent: 14 + MediaQuery.textScalerOf(context).scale(54),
    );

/// A long list with the draggable scrollbar.
class BrowseList extends StatefulWidget {
  const BrowseList({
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
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<BrowseList> createState() => _BrowseListState();
}

class _BrowseListState extends State<BrowseList> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => QuickScroll(
    controller: _scroll,
    labelAt: (at) => widget.labelAt((at * (widget.count - 1)).round()),
    child: LayoutBuilder(
      builder: (context, box) => GridView.builder(
        key: PageStorageKey(widget.storageId),
        controller: _scroll,
        // The scrollbar has an empty strip to itself, wide enough that a thumb
        // reaching for it never lands on a song.
        padding: const EdgeInsets.fromLTRB(
          browseEdge,
          4,
          QuickScroll.strip,
          20,
        ),
        gridDelegate: browseColumns(
          context,
          box.maxWidth - browseEdge - QuickScroll.strip,
        ),
        itemCount: widget.count,
        itemBuilder: widget.itemBuilder,
      ),
    ),
  );
}

/// A station, film or song.
class BrowseItem extends StatelessWidget {
  const BrowseItem({
    super.key,
    required this.art,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.marked = false,
  });

  final Widget art;
  final String title;
  final String subtitle;

  /// Whether this is what is playing.
  final bool marked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = marked ? colors.onSecondaryContainer : colors.onSurface;
    return Material(
      color: marked ? colors.secondaryContainer : colors.surface,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(7, 0, 5, 0),
          child: Row(
            children: [
              SizedBox.square(dimension: 38, child: art),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.25,
                        fontWeight: marked ? FontWeight.w500 : null,
                        color: ink,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: marked ? ink : colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The name above a group.
class BrowseHeading extends StatelessWidget {
  const BrowseHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(browseEdge + 4, 18, browseEdge, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}
