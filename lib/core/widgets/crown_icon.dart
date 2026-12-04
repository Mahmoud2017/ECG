import 'package:material_ui/material_ui.dart';

/// Outline crown used for plans/subscription (same shape as the design's SVG:
/// `M2 8l4 10h12l4-10-6 4-4-7-4 7z` on a 24×24 grid, 2px round stroke).
class CrownIcon extends StatelessWidget {
  const CrownIcon({super.key, this.size = 24, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _CrownPainter(color ?? IconTheme.of(context).color ?? Colors.black)),
  );
}

class _CrownPainter extends CustomPainter {
  _CrownPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final path = Path()
      ..moveTo(2 * s, 8 * s)
      ..lineTo(6 * s, 18 * s)
      ..lineTo(18 * s, 18 * s)
      ..lineTo(22 * s, 8 * s)
      ..lineTo(16 * s, 12 * s)
      ..lineTo(12 * s, 5 * s)
      ..lineTo(8 * s, 12 * s)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * s
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_CrownPainter old) => old.color != color;
}
