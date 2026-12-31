import 'package:material_ui/material_ui.dart';

import '../stations.dart';

/// Drawn cover art: a flat colour with initials. The colour comes from the
/// film, so songs from one film look alike, as an album would.
class Artwork extends StatelessWidget {
  Artwork.song(Song song, {super.key, this.radius = 10})
    : _seed = song.film ?? song.title,
      _icon = null;

  Artwork.station(Station station, {super.key, this.radius = 10})
    : _seed = station.name,
      _icon = _icons[station.name];

  final double radius;
  final String _seed;
  final IconData? _icon;

  /// Stations named after people show initials instead.
  static const _icons = {
    'Top 300': Icons.star,
    'Romantic': Icons.favorite,
    'Sad': Icons.water_drop,
    'Happy': Icons.wb_sunny,
    'Ghazal': Icons.nightlight_round,
    'Film Instrumental': Icons.piano,
    'Hindustani Classical': Icons.graphic_eq,
    'Geetmala': Icons.radio,
  };

  // Light background with dark ink; swapped round in the dark theme.
  static const _colors = [
    (Color(0xFFD3E3FD), Color(0xFF0B4AA8)),
    (Color(0xFFFFDCC7), Color(0xFF8A3B12)),
    (Color(0xFFD0EBD6), Color(0xFF1E6135)),
    (Color(0xFFF9D8E3), Color(0xFF8C2349)),
    (Color(0xFFE4DBFA), Color(0xFF53369C)),
    (Color(0xFFFBE7B0), Color(0xFF6F5200)),
    (Color(0xFFCBEBEE), Color(0xFF0F5D66)),
    (Color(0xFFE1E3E8), Color(0xFF41474F)),
  ];

  // String.hashCode may differ between launches; colours must not.
  static int _index(String text) =>
      text.codeUnits.fold(7, (h, c) => (h * 31 + c) & 0x3FFFFFFF) %
      _colors.length;

  static final _notLetters = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  static String _initials(String text) => [
    for (final word in text.split(_notLetters))
      if (word.isNotEmpty) word[0].toUpperCase(),
  ].take(2).join();

  @override
  Widget build(BuildContext context) {
    final (light, dark) = _colors[_index(_seed)];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? light : dark;
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isDark ? dark : light,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final side = box.biggest.shortestSide;
            return Center(
              child: _icon != null
                  ? Icon(_icon, size: side * 0.55, color: ink)
                  : Text(
                      _initials(_seed),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: side * 0.4,
                        height: 1,
                        fontWeight: FontWeight.w500,
                        color: ink,
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }
}
