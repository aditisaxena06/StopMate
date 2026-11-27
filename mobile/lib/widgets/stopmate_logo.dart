import 'package:material_ui/material_ui.dart';

/// Original StopMate geometric emblem: a transit stop ring paired with
/// a calm directional beacon dot.
class StopMateLogo extends StatelessWidget {
  const StopMateLogo({
    super.key,
    this.size = 36,
    this.showWordmark = false,
  });

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mark = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _StopMateLogoPainter(
          outerColor: scheme.primary,
          accentColor: scheme.secondary,
          centerColor: scheme.surface,
        ),
      ),
    );

    if (!showWordmark) {
      return mark;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 10),
        Text(
          'StopMate',
          style: TextStyle(
            fontSize: size * 0.56,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: scheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _StopMateLogoPainter extends CustomPainter {
  const _StopMateLogoPainter({
    required this.outerColor,
    required this.accentColor,
    required this.centerColor,
  });

  final Color outerColor;
  final Color accentColor;
  final Color centerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;

    // Outer transit ring
    final ringPaint = Paint()
      ..color = outerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.14
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.78),
      -0.35,
      5.35,
      false,
      ringPaint,
    );

    // Arrival beacon arc
    final accentPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.14
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.78),
      5.15,
      0.58,
      false,
      accentPaint,
    );

    // Inner stop dot
    final dotPaint = Paint()
      ..color = outerColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.28, dotPaint);

    // Core pinpoint highlight
    final corePaint = Paint()
      ..color = centerColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.10, corePaint);
  }

  @override
  bool shouldRepaint(covariant _StopMateLogoPainter oldDelegate) {
    return oldDelegate.outerColor != outerColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.centerColor != centerColor;
  }
}
