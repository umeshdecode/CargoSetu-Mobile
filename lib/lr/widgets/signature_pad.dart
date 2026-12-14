import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart' show Trans;

/// Controller for [SignaturePad]: holds the strokes and exports them as a PNG.
class SignatureController extends ChangeNotifier {
  final List<List<Offset>> _strokes = [];
  Size _size = Size.zero;

  List<List<Offset>> get strokes => _strokes;
  bool get isEmpty => _strokes.every((s) => s.length < 2);

  void _start(Offset p) {
    _strokes.add([p]);
    notifyListeners();
  }

  void _add(Offset p) {
    if (_strokes.isEmpty) return;
    _strokes.last.add(p);
    notifyListeners();
  }

  void clear() {
    _strokes.clear();
    notifyListeners();
  }

  /// The signature as a PNG with a white background, or null when nothing is drawn.
  Future<Uint8List?> toPng({double pixelRatio = 2}) async {
    if (isEmpty || _size == Size.zero) return null;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(pixelRatio);
    canvas.drawRect(Offset.zero & _size, Paint()..color = Colors.white);
    SignaturePainter(_strokes).paint(canvas, _size);
    final image = await recorder.endRecording().toImage(
          (_size.width * pixelRatio).round(),
          (_size.height * pixelRatio).round(),
        );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }
}

/// A box the receiver signs in with a finger.
class SignaturePad extends StatelessWidget {
  final SignatureController controller;
  final double height;
  const SignaturePad({super.key, required this.controller, this.height = 170});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      controller._size = Size(c.maxWidth, height);
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: GestureDetector(
            onPanStart: (d) => controller._start(d.localPosition),
            onPanUpdate: (d) => controller._add(d.localPosition),
            child: AnimatedBuilder(
              animation: controller,
              builder: (_, _) => Stack(children: [
                if (controller.isEmpty)
                  Center(child: Text('Receiver signs here'.tr, style: TextStyle(color: Color(0xFF94A3B8)))),
                Positioned.fill(child: CustomPaint(painter: SignaturePainter(controller.strokes))),
              ]),
            ),
          ),
        ),
      );
    });
  }
}

class SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;
  SignaturePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.length < 2) continue;
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final p in s.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant SignaturePainter old) => true;
}
