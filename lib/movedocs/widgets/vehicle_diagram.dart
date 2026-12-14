import 'package:flutter/material.dart';

/// One damage mark to draw: [x] and [y] from 0 to 1, a number and a colour.
class DiagramMark {
  final double x;
  final double y;
  final String label;
  final Color color;
  const DiagramMark(this.x, this.y, this.label, this.color);
}

/// The car (top view) or bike (side view) drawing of the vehicle condition report, front on the right.
/// Same shapes and 200 × 100 grid as the PDF (templates/documents/vehicle-condition.html), so marks
/// land in the same place. [onTap] gets the tapped point as 0..1 fractions.
class VehicleDiagram extends StatelessWidget {
  final String diagram;
  final List<DiagramMark> marks;
  final void Function(double x, double y)? onTap;
  final void Function(int index)? onMarkTap;

  const VehicleDiagram({super.key, required this.diagram, this.marks = const [], this.onTap, this.onMarkTap});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 2,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: onTap == null
              ? null
              : (d) => onTap!((d.localPosition.dx / w).clamp(0.0, 1.0), (d.localPosition.dy / h).clamp(0.0, 1.0)),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: CustomPaint(painter: VehiclePainter(diagram))),
            for (var i = 0; i < marks.length; i++)
              Positioned(
                left: marks[i].x * w - 12,
                top: marks[i].y * h - 12,
                child: GestureDetector(
                  onTap: onMarkTap == null ? null : () => onMarkTap!(i),
                  child: Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: marks[i].color,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(marks[i].label,
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
          ]),
        );
      }),
    );
  }
}

class VehiclePainter extends CustomPainter {
  final String diagram;
  VehiclePainter(this.diagram);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 200, size.height / 100);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF555555)
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    Paint fill(int c) => Paint()..color = Color(c);
    void rrect(double x, double y, double w, double h, double r, int color) {
      final rr = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
      canvas.drawRRect(rr, fill(color));
      canvas.drawRRect(rr, line);
    }

    void poly(List<Offset> pts, int color) {
      final p = Path()..addPolygon(pts, true);
      canvas.drawPath(p, fill(color));
      canvas.drawPath(p, line);
    }

    if (diagram == 'BIKE') {
      line.strokeWidth = 1.6;
      for (final cx in [45.0, 158.0]) {
        canvas.drawCircle(Offset(cx, 68), 22, line);
        canvas.drawCircle(Offset(cx, 68), 4, fill(0xFF888888));
        canvas.drawCircle(Offset(cx, 68), 4, line);
      }
      canvas.drawPath(Path()..moveTo(45, 68)..lineTo(85, 45)..lineTo(130, 45)..lineTo(158, 68), line);
      canvas.drawPath(Path()..moveTo(85, 45)..lineTo(100, 68)..lineTo(130, 45), line);
      rrect(68, 34, 42, 8, 4, 0xFF666666);
      final tank = Path()
        ..moveTo(110, 36)
        ..quadraticBezierTo(125, 27, 140, 37)
        ..lineTo(133, 46)
        ..lineTo(112, 46)
        ..close();
      canvas.drawPath(tank, fill(0xFFDFE7F0));
      canvas.drawPath(tank, line);
      canvas.drawPath(Path()..moveTo(140, 40)..lineTo(150, 22)..lineTo(161, 19), line);
      canvas.drawCircle(const Offset(164, 31), 5, fill(0xFFFDE68A));
      canvas.drawCircle(const Offset(164, 31), 5, line);
      canvas.drawLine(const Offset(68, 73), const Offset(112, 73), Paint()
        ..color = const Color(0xFF555555)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round);
    } else {
      for (final p in const [Offset(40, 10), Offset(134, 10), Offset(40, 81), Offset(134, 81)]) {
        rrect(p.dx, p.dy, 26, 9, 3, 0xFF888888);
      }
      rrect(22, 18, 156, 64, 20, 0xFFFFFFFF);
      rrect(60, 26, 68, 48, 6, 0xFFF2F4F7);
      poly(const [Offset(128, 26), Offset(146, 31), Offset(146, 69), Offset(128, 74)], 0xFFDFE7F0);
      poly(const [Offset(60, 27), Offset(47, 33), Offset(47, 67), Offset(60, 73)], 0xFFDFE7F0);
      rrect(124, 11, 8, 6, 2, 0xFFFFFFFF);
      rrect(124, 83, 8, 6, 2, 0xFFFFFFFF);
      rrect(172, 25, 4, 10, 1.5, 0xFFFDE68A);
      rrect(172, 65, 4, 10, 1.5, 0xFFFDE68A);
      rrect(24, 25, 3, 10, 1.5, 0xFFFCA5A5);
      rrect(24, 65, 3, 10, 1.5, 0xFFFCA5A5);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(VehiclePainter old) => old.diagram != diagram;
}

/// "#RRGGBB" to a colour, with a fallback.
Color hexColor(String? hex, {Color fallback = const Color(0xFFB91C1C)}) {
  if (hex == null || !hex.startsWith('#') || (hex.length != 7)) return fallback;
  final v = int.tryParse(hex.substring(1), radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}
