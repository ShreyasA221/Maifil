import 'package:material_ui/material_ui.dart';

/// The app's logo: a white record on blue, with a play sign as its label. The
/// launcher icon in android/app/src/main/res is the same drawing.
class Logo extends StatelessWidget {
  const Logo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: const _LogoPainter()),
  );
}

/// The logo in front of the app's name.
class AppName extends StatelessWidget {
  const AppName({super.key, required this.logoSize, this.style});

  final double logoSize;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Logo(size: logoSize),
      SizedBox(width: logoSize * 0.35),
      Flexible(
        child: Text('Maifil', overflow: TextOverflow.ellipsis, style: style),
      ),
    ],
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  static const _blue = Color(0xFF0B57D0);
  static const _white = Color(0xFFFFFFFF);

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn 80 units wide, with the record's centre in the middle.
    canvas
      ..save()
      ..scale(size.width / 80)
      ..drawRRect(
        RRect.fromLTRBR(0, 0, 80, 80, const Radius.circular(18)),
        Paint()..color = _blue,
      )
      ..translate(40, 40)
      ..drawCircle(Offset.zero, 30, Paint()..color = _white);
    final groove = Paint()
      ..color = const Color(0xFFB5CDF3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final play = Path()
      ..moveTo(-4, -7)
      ..lineTo(-4, 7)
      ..lineTo(8, 0)
      ..close();
    canvas
      ..drawCircle(Offset.zero, 25, groove)
      ..drawCircle(Offset.zero, 20, groove)
      ..drawCircle(Offset.zero, 15, Paint()..color = _blue)
      ..drawPath(play, Paint()..color = _white)
      ..drawPath(
        play,
        Paint()
          ..color = _white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}
