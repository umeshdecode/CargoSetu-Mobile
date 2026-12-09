import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cargo_setu/company/image_editing/ink_cleaner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// A photo of a signature on paper, drawn in code: warm-tinted paper that gets
/// darker towards the bottom-right (shadow), sensor noise, a blue ink stroke,
/// a filled red stamp blob, a faint pencil line and a speck of dust.
const int w = 400, h = 300;

Uint8List paperPhoto({bool faintLine = false, bool speck = false}) {
  final rnd = math.Random(7);
  final p = Uint8List(w * h * 4);

  void put(int x, int y, num r, num g, num b) {
    if (x < 0 || y < 0 || x >= w || y >= h) return;
    final i = (y * w + x) * 4;
    p[i] = r.round().clamp(0, 255);
    p[i + 1] = g.round().clamp(0, 255);
    p[i + 2] = b.round().clamp(0, 255);
    p[i + 3] = 255;
  }

  double shade(int x, int y) => 235 - 60 * (x / w) * (y / h);

  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final s = shade(x, y);
      put(x, y, s + rnd.nextInt(9) - 4, s * 0.96 + rnd.nextInt(9) - 4,
          s * 0.86 + rnd.nextInt(9) - 4);
    }
  }

  void disc(int cx, int cy, int radius, List<int> c) {
    for (var y = cy - radius; y <= cy + radius; y++) {
      for (var x = cx - radius; x <= cx + radius; x++) {
        if ((x - cx) * (x - cx) + (y - cy) * (y - cy) <= radius * radius) {
          put(x, y, c[0], c[1], c[2]);
        }
      }
    }
  }

  // Blue signature stroke.
  for (var x = 60; x <= 300; x++) {
    disc(x, (150 + 30 * math.sin(x / 25)).round(), 3, const [30, 50, 150]);
  }
  // Filled red stamp blob, larger than one paper-estimate block.
  disc(330, 70, 30, const [200, 40, 60]);

  if (faintLine) {
    for (var x = 50; x <= 350; x++) {
      for (var y = 259; y <= 261; y++) {
        final s = shade(x, y);
        put(x, y, s * 0.82, s * 0.96 * 0.82, s * 0.86 * 0.82);
      }
    }
  }
  if (speck) {
    for (var y = 40; y < 42; y++) {
      for (var x = 40; x < 42; x++) {
        put(x, y, 90, 90, 90);
      }
    }
  }
  return p;
}

int alphaAt(Uint8List rgba, int x, int y) => rgba[(y * w + x) * 4 + 3];

int strokeY(int x) => (150 + 30 * math.sin(x / 25)).round();

Uint8List encode(Uint8List rgba, int width, int height, {bool jpg = false}) {
  final image = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgba.buffer,
      numChannels: 4,
      order: img.ChannelOrder.rgba);
  return jpg ? img.encodeJpg(image, quality: 90) : img.encodePng(image);
}

void main() {
  group('removePaper', () {
    final out = removePaper(paperPhoto(), w, h);

    test('paper becomes transparent, including the shadowed corner', () {
      expect(alphaAt(out, 200, 40), 0);
      expect(alphaAt(out, 20, 280), 0);
      expect(alphaAt(out, 395, 295), 0, reason: 'shadow is still paper');
    });

    test('ink stays solid and keeps its colour', () {
      final x = 150, y = strokeY(150);
      expect(alphaAt(out, x, y), 255);
      final i = (y * w + x) * 4;
      expect(out[i + 2], greaterThan(out[i] + 60), reason: 'still blue');
    });

    test('a large filled stamp area is not mistaken for paper', () {
      expect(alphaAt(out, 330, 70), 255);
      final i = (70 * w + 330) * 4;
      expect(out[i], greaterThan(out[i + 2] + 60), reason: 'still red');
    });

    test('fixed ink colours replace the photographed colour', () {
      final black = removePaper(paperPhoto(), w, h, colour: InkColour.black);
      final i = (strokeY(150) * w + 150) * 4;
      expect(black.sublist(i, i + 4), [0x1A, 0x1A, 0x1A, 255]);
    });

    test('sensitivity decides whether faint strokes are kept', () {
      final photo = paperPhoto(faintLine: true);
      final strict = removePaper(photo, w, h, sensitivity: 0);
      final loose = removePaper(photo, w, h, sensitivity: 1);
      expect(alphaAt(strict, 200, 260), 0);
      expect(alphaAt(loose, 200, 260), greaterThan(200));
      expect(alphaAt(loose, 200, 40), 0, reason: 'paper stays clear');
    });

    test('pixels that were already transparent stay transparent', () {
      final photo = paperPhoto();
      for (var y = 0; y < 20; y++) {
        for (var x = 0; x < w; x++) {
          photo[(y * w + x) * 4 + 3] = 0;
        }
      }
      final cleaned = removePaper(photo, w, h);
      expect(alphaAt(cleaned, 100, 10), 0);
      expect(alphaAt(cleaned, 150, strokeY(150)), 255);
    });
  });

  group('removeSpecks', () {
    test('drops a dust speck but keeps the signature', () {
      final out = removePaper(paperPhoto(speck: true), w, h);
      expect(alphaAt(out, 40, 40), greaterThan(0), reason: 'speck seen first');
      removeSpecks(out, w, h);
      expect(alphaAt(out, 40, 40), 0);
      expect(alphaAt(out, 150, strokeY(150)), 255);
      expect(alphaAt(out, 330, 70), 255);
    });

    test('does nothing to an empty image', () {
      final empty = Uint8List(w * h * 4);
      removeSpecks(empty, w, h);
      expect(empty.every((v) => v == 0), isTrue);
    });
  });

  group('inkBounds', () {
    test('wraps the ink with a small margin', () {
      final out = removePaper(paperPhoto(speck: true), w, h);
      removeSpecks(out, w, h);
      final b = inkBounds(out, w, h)!;
      // Ink spans x 57..360 and y ~40..183.
      expect(b.x, inRange(40, 57));
      expect(b.x + b.width, inRange(361, 380));
      expect(b.y, inRange(20, 40));
      expect(b.y + b.height, inRange(184, 200));
    });

    test('is null when nothing is visible', () {
      expect(inkBounds(Uint8List(w * h * 4), w, h), isNull);
    });
  });

  group('cleanInkImage', () {
    test('turns a JPEG photo into a trimmed transparent PNG', () {
      final result = cleanInkImage(InkCleanRequest(
        bytes: encode(paperPhoto(speck: true), w, h, jpg: true),
      ));
      expect(result.inkFound, isTrue);
      expect(result.width, lessThan(w));
      expect(result.height, lessThan(h));

      final png = img.decodePng(result.png)!;
      expect(png.width, result.width);
      expect(png.getPixel(0, 0).a, 0, reason: 'corners are see-through');
      expect(png.getPixel(png.width - 1, png.height - 1).a, 0);
    });

    test('keeps the full frame when trimming is off', () {
      final result = cleanInkImage(InkCleanRequest(
        bytes: encode(paperPhoto(), w, h),
        trim: false,
      ));
      expect(result.width, w);
      expect(result.height, h);
    });

    test('limits the size of the result', () {
      final result = cleanInkImage(InkCleanRequest(
        bytes: encode(paperPhoto(), w, h),
        trim: false,
        maxSide: 200,
      ));
      expect(result.width, 200);
      expect(result.height, 150);
    });

    test('reports blank paper as having no ink', () {
      final blank = Uint8List(w * h * 4);
      for (var k = 0; k < blank.length; k += 4) {
        blank[k] = 240;
        blank[k + 1] = 238;
        blank[k + 2] = 230;
        blank[k + 3] = 255;
      }
      final result = cleanInkImage(InkCleanRequest(bytes: encode(blank, w, h)));
      expect(result.inkFound, isFalse);
    });

    test('rejects data that is not an image', () {
      expect(
        () => cleanInkImage(InkCleanRequest(bytes: Uint8List.fromList([1, 2, 3]))),
        throwsFormatException,
      );
    });
  });

  group('imageHasTransparency', () {
    test('photos have none', () {
      expect(imageHasTransparency(encode(paperPhoto(), w, h, jpg: true)), isFalse);
      expect(imageHasTransparency(encode(paperPhoto(), w, h)), isFalse);
    });

    test('an already cleaned PNG has some', () {
      final cleaned = cleanInkImage(
          InkCleanRequest(bytes: encode(paperPhoto(), w, h), trim: false));
      expect(imageHasTransparency(cleaned.png), isTrue);
    });
  });

  group('prepareUploadImage', () {
    test('small images stay PNG', () {
      final up = prepareUploadImage(
          UploadImageRequest(bytes: encode(paperPhoto(), w, h)));
      expect(up.extension, 'png');
      expect(up.width, w);
    });

    test('large opaque photos become JPEG under the size limit', () {
      final up = prepareUploadImage(UploadImageRequest(
        bytes: encode(paperPhoto(), w, h),
        maxBytes: 60 * 1024,
      ));
      expect(up.extension, 'jpg');
      expect(up.bytes.length, lessThanOrEqualTo(60 * 1024));
    });

    test('transparent images stay PNG and shrink to fit', () {
      final cleaned = removePaper(paperPhoto(), w, h);
      // Paper noise makes this PNG large enough to need shrinking.
      final noisy = Uint8List.fromList(cleaned);
      final rnd = math.Random(3);
      for (var k = 0; k < noisy.length; k += 4) {
        if (noisy[k + 3] > 0) continue;
        noisy[k] = rnd.nextInt(256);
        noisy[k + 1] = rnd.nextInt(256);
        noisy[k + 2] = rnd.nextInt(256);
        noisy[k + 3] = 128 + rnd.nextInt(100);
      }
      final source = encode(noisy, w, h);
      final up = prepareUploadImage(UploadImageRequest(
        bytes: source,
        maxBytes: source.length ~/ 2,
      ));
      expect(up.extension, 'png');
      expect(up.bytes.length, lessThanOrEqualTo(source.length ~/ 2));
      expect(up.width, lessThan(w));
    });

    test('limits the longest side', () {
      final up = prepareUploadImage(
          UploadImageRequest(bytes: encode(paperPhoto(), w, h), maxSide: 100));
      expect(up.width, 100);
      expect(up.height, 75);
    });
  });
}
