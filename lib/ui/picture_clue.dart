import 'package:material_ui/material_ui.dart';

/// Original simple picture clues. No third-party artwork.
class PictureClue extends StatelessWidget {
  const PictureClue({super.key, required this.id, required this.color});

  final String id;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PicturePainter(id, color),
      child: const SizedBox.expand(),
    );
  }
}

class _PicturePainter extends CustomPainter {
  _PicturePainter(this.id, this.color);

  final String id;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.08
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.32;
    switch (id) {
      case 'sun':
        canvas.drawCircle(c, r * 0.55, fill);
        for (var i = 0; i < 8; i++) {
          final a = i * 3.14159 / 4;
          canvas.drawLine(
            c + Offset.fromDirection(a, r * 0.75),
            c + Offset.fromDirection(a, r * 1.15),
            paint,
          );
        }
      case 'moon':
        canvas.drawCircle(c, r, paint);
        canvas.drawCircle(c + Offset(r * 0.35, -r * 0.1), r * 0.75, Paint()..color = const Color(0x00000000)..blendMode = BlendMode.clear);
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), 0.6, 4.2, false, paint);
      case 'house':
        final path = Path()
          ..moveTo(c.dx - r, c.dy)
          ..lineTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy)
          ..close();
        canvas.drawPath(path, paint);
        canvas.drawRect(Rect.fromCenter(center: c + Offset(0, r * 0.45), width: r * 1.3, height: r), paint);
      case 'tree':
        canvas.drawCircle(c + Offset(0, -r * 0.25), r * 0.7, paint);
        canvas.drawLine(c + Offset(0, r * 0.3), c + Offset(0, r * 1.1), paint);
      case 'heart':
        final path = Path()
          ..moveTo(c.dx, c.dy + r * 0.7)
          ..cubicTo(c.dx - r * 1.3, c.dy - r * 0.1, c.dx - r * 0.4, c.dy - r, c.dx, c.dy - r * 0.25)
          ..cubicTo(c.dx + r * 0.4, c.dy - r, c.dx + r * 1.3, c.dy - r * 0.1, c.dx, c.dy + r * 0.7);
        canvas.drawPath(path, fill);
      case 'star':
        canvas.drawCircle(c, r * 0.2, fill);
        canvas.drawLine(c + Offset(0, -r), c + Offset(0, r), paint);
        canvas.drawLine(c + Offset(-r, 0), c + Offset(r, 0), paint);
      default:
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCircle(center: c, radius: r), const Radius.circular(4)),
          paint,
        );
        canvas.drawCircle(c, r * 0.25, fill);
    }
  }

  @override
  bool shouldRepaint(covariant _PicturePainter oldDelegate) =>
      oldDelegate.id != id || oldDelegate.color != color;
}
