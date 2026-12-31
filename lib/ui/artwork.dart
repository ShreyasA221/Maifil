import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../stations.dart';
import 'scope.dart';

/// A plain grey record, the same for every song.
class RecordArt extends StatelessWidget {
  const RecordArt({super.key, this.radius = 10});

  final double radius;

  @override
  Widget build(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _backing(Theme.of(context).brightness),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: CustomPaint(
          painter: light
              ? const _Record(
                  disc: Color(0xFF4A4E55),
                  groove: Color(0xFF62676F),
                  label: Color(0xFFC9CDD3),
                )
              : const _Record(
                  disc: Color(0xFF111213),
                  groove: Color(0xFF2B2D31),
                  label: Color(0xFF6B7076),
                ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _Record extends CustomPainter {
  const _Record({
    required this.disc,
    required this.groove,
    required this.label,
  });

  final Color disc;
  final Color groove;
  final Color label;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.shortestSide * 0.39;
    canvas.drawCircle(centre, r, Paint()..color = disc);
    final line = Paint()
      ..color = groove
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.025;
    for (final at in const [0.84, 0.68, 0.52]) {
      canvas.drawCircle(centre, r * at, line);
    }
    canvas
      ..drawCircle(centre, r * 0.34, Paint()..color = label)
      ..drawCircle(centre, r * 0.06, Paint()..color = disc);
  }

  @override
  bool shouldRepaint(_Record old) => disc != old.disc;
}

/// The cover picture stored in the song file, or the record without one.
class CoverArt extends StatelessWidget {
  const CoverArt(this.song, {super.key, this.radius = 10});

  final Song song;
  final double radius;

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    key: ValueKey(song.file),
    future: Scope.of(context).app.coverOf(song),
    builder: (context, cover) {
      final record = RecordArt(radius: radius);
      final bytes = cover.data;
      if (bytes == null) return record;
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.memory(
          bytes,
          fit: BoxFit.cover,
          cacheWidth: 900,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => record,
        ),
      );
    },
  );
}

/// What kind of station it is, in the same grey for all.
IconData stationIcon(Station station) => switch (station.name) {
  'Top 300' => Icons.star_outline,
  'Romantic' => Icons.favorite_border,
  'Sad' => Icons.water_drop_outlined,
  'Happy' => Icons.wb_sunny_outlined,
  'Ghazal' => Icons.nightlight_outlined,
  'Film Instrumental' => Icons.graphic_eq,
  'Hindustani Classical' => Icons.album_outlined,
  'Geetmala' => Icons.radio_outlined,
  _ => switch (station.group) {
    'Composers' => Icons.piano,
    'Lyricists' => Icons.edit_outlined,
    _ => Icons.mic_none,
  },
};

/// A grey icon where songs have the record.
class IconArt extends StatelessWidget {
  const IconArt(this.icon, {super.key, this.radius = 10});

  final IconData icon;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _backing(theme.brightness),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Icon(
          icon,
          size: box.biggest.shortestSide * 0.45,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

Color _backing(Brightness brightness) =>
    Color(brightness == Brightness.light ? 0xFFE6E8EC : 0xFF292B2F);
