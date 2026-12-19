import 'package:flutter/material.dart';

/// A small side-view truck drawn for a body shape (VEHICLE_BODY_TYPE meta "shape"):
/// open, container, flatbed, lowbed, semibed, tipper, tanker or lcv. Unknown shapes draw "open".
class TruckBodyIcon extends StatelessWidget {
  final String? shape;
  final double width;
  final Color color;
  final bool selected;

  const TruckBodyIcon({
    super.key,
    required this.shape,
    this.width = 56,
    this.color = const Color(0xFF2563EB),
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width * 0.5,
      child: CustomPaint(painter: _TruckPainter(shape ?? 'open', color)),
    );
  }
}

class _TruckPainter extends CustomPainter {
  final String shape;
  final Color color;

  _TruckPainter(this.shape, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = Paint()..color = color;
    final dark = Paint()..color = Color.lerp(color, Colors.black, 0.35)!;
    final glass = Paint()..color = const Color(0xFFDBEAFE);
    final tyre = Paint()..color = const Color(0xFF1E293B);
    final hub = Paint()..color = const Color(0xFFCBD5E1);

    final small = shape == 'lcv';
    final cabW = w * (small ? 0.30 : 0.22);
    final cabLeft = w - cabW - w * 0.02;
    final chassisY = h * 0.74;
    final wheelR = h * (small ? 0.12 : 0.13);

    // Chassis rail
    canvas.drawRRect(
      RRect.fromLTRBR(w * 0.04, chassisY - h * 0.05, w * 0.98, chassisY + h * 0.02, const Radius.circular(2)),
      dark,
    );

    // Cab with window
    final cabTop = h * (small ? 0.30 : 0.22);
    final cab = Path()
      ..moveTo(cabLeft, chassisY)
      ..lineTo(cabLeft, cabTop)
      ..lineTo(cabLeft + cabW * 0.62, cabTop)
      ..quadraticBezierTo(cabLeft + cabW, cabTop + h * 0.02, cabLeft + cabW, cabTop + h * 0.22)
      ..lineTo(cabLeft + cabW, chassisY)
      ..close();
    canvas.drawPath(cab, dark);
    canvas.drawRRect(
      RRect.fromLTRBR(cabLeft + cabW * 0.45, cabTop + h * 0.06, cabLeft + cabW * 0.92, cabTop + h * 0.22,
          const Radius.circular(2)),
      glass,
    );

    // Cargo body
    final left = w * 0.04;
    final right = cabLeft - w * 0.02;
    final top = h * 0.10;
    final base = chassisY - h * 0.05;
    switch (shape) {
      case 'container':
        canvas.drawRRect(RRect.fromLTRBR(left, top, right, base, const Radius.circular(3)), body);
        final line = Paint()
          ..color = Colors.white.withValues(alpha: 0.35)
          ..strokeWidth = 1;
        for (var i = 1; i < 4; i++) {
          final x = left + (right - left) * i / 4;
          canvas.drawLine(Offset(x, top + 3), Offset(x, base - 3), line);
        }
        break;
      case 'flatbed':
        canvas.drawRect(Rect.fromLTRB(left, base - h * 0.07, right, base), body);
        break;
      case 'lowbed':
        final p = Path()
          ..moveTo(left, base - h * 0.16)
          ..lineTo(left + (right - left) * 0.18, base - h * 0.16)
          ..lineTo(left + (right - left) * 0.24, base + h * 0.04)
          ..lineTo(right - (right - left) * 0.12, base + h * 0.04)
          ..lineTo(right - (right - left) * 0.06, base - h * 0.16)
          ..lineTo(right, base - h * 0.16)
          ..lineTo(right, base - h * 0.08)
          ..lineTo(left, base - h * 0.08)
          ..close();
        canvas.drawPath(p, body);
        break;
      case 'semibed':
        final p = Path()
          ..moveTo(left, base - h * 0.06)
          ..lineTo(right - (right - left) * 0.25, base - h * 0.06)
          ..lineTo(right - (right - left) * 0.2, base - h * 0.14)
          ..lineTo(right, base - h * 0.14)
          ..lineTo(right, base)
          ..lineTo(left, base)
          ..close();
        canvas.drawPath(p, body);
        break;
      case 'tipper':
        final p = Path()
          ..moveTo(left, top + h * 0.12)
          ..lineTo(right, top + h * 0.04)
          ..lineTo(right - (right - left) * 0.06, base)
          ..lineTo(left + (right - left) * 0.08, base)
          ..close();
        canvas.drawPath(p, body);
        break;
      case 'tanker':
        canvas.drawRRect(
          RRect.fromLTRBR(left, top + h * 0.10, right, base, Radius.circular((base - top) / 2)),
          body,
        );
        canvas.drawRect(
          Rect.fromLTRB(left + (right - left) * 0.45, top + h * 0.02, left + (right - left) * 0.58, top + h * 0.12),
          dark,
        );
        break;
      default: // open and lcv: low side walls
        final wallTop = small ? h * 0.40 : h * 0.34;
        canvas.drawRRect(RRect.fromLTRBR(left, wallTop, right, base, const Radius.circular(2)), body);
        final rail = Paint()
          ..color = Colors.white.withValues(alpha: 0.4)
          ..strokeWidth = 1;
        canvas.drawLine(Offset(left + 2, wallTop + (base - wallTop) / 2), Offset(right - 2, wallTop + (base - wallTop) / 2), rail);
    }

    // Wheels: rear pair, front
    final wheelY = chassisY + wheelR * 0.55;
    final rear = small ? [left + (right - left) * 0.35] : [left + (right - left) * 0.18, left + (right - left) * 0.36];
    for (final x in [...rear, cabLeft + cabW * 0.5]) {
      canvas.drawCircle(Offset(x, wheelY), wheelR, tyre);
      canvas.drawCircle(Offset(x, wheelY), wheelR * 0.42, hub);
    }
  }

  @override
  bool shouldRepaint(covariant _TruckPainter old) => old.shape != shape || old.color != color;
}
