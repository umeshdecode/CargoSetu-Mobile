import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Image processing for company logo, seal/stamp and signature uploads.
///
/// Everything here is plain Dart (no Flutter), so it can run in a background
/// isolate through `compute` and be unit tested directly.
///
/// Signatures and stamps are often photographed on white paper. Pasting that
/// photo straight onto a quotation shows a grey/yellow box with shadows around
/// the ink. [cleanInkImage] keeps only the ink and makes the paper transparent:
///
/// 1. The paper colour is estimated locally (a coarse grid of bright
///    percentiles, smoothed and interpolated), so uneven lighting, shadows and a
///    warm colour cast are all treated as paper.
/// 2. Each pixel is white-balanced against that local paper colour. How far its
///    darkest channel is from white decides how much of it is ink. Using the
///    darkest channel also keeps light coloured ink (a faded red stamp).
/// 3. Ink colour is recovered from the blend with the paper, so edges stay
///    smooth and blue ink stays blue.
/// 4. Tiny specks of dust are dropped and the result is trimmed to the ink.

/// Colour used for the ink in the cleaned image.
enum InkColour { original, black, blue }

/// Input for [cleanInkImage]. Sendable to another isolate.
class InkCleanRequest {
  /// Encoded image (PNG or JPEG).
  final Uint8List bytes;

  /// 0 = keep only strong ink, 1 = keep faint strokes too.
  final double sensitivity;
  final InkColour colour;

  /// Crop to the ink with a small margin.
  final bool trim;

  /// Longest side of the result, in pixels.
  final int maxSide;

  const InkCleanRequest({
    required this.bytes,
    this.sensitivity = 0.5,
    this.colour = InkColour.original,
    this.trim = true,
    this.maxSide = 1000,
  });
}

/// Output of [cleanInkImage].
class InkCleanResult {
  /// Transparent PNG.
  final Uint8List png;
  final int width;
  final int height;

  /// False when nothing that looks like ink was found.
  final bool inkFound;

  const InkCleanResult({
    required this.png,
    required this.width,
    required this.height,
    required this.inkFound,
  });
}

/// Removes the paper background from a photo of a signature or stamp.
/// Top-level so it can be passed to `compute`.
InkCleanResult cleanInkImage(InkCleanRequest request) {
  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) {
    throw const FormatException('Could not read the image');
  }
  final src = _toRgba8(_limitSide(decoded, 1600));
  final w = src.width;
  final h = src.height;
  final rgba = src.getBytes(order: img.ChannelOrder.rgba);

  final out = removePaper(rgba, w, h,
      sensitivity: request.sensitivity, colour: request.colour);
  removeSpecks(out, w, h);

  var result = _fromRgba(out, w, h);
  final bounds = inkBounds(out, w, h);
  if (request.trim && bounds != null) {
    result = img.copyCrop(result,
        x: bounds.x, y: bounds.y, width: bounds.width, height: bounds.height);
  }
  result = _limitSide(result, request.maxSide);

  return InkCleanResult(
    png: img.encodePng(result, level: 6),
    width: result.width,
    height: result.height,
    inkFound: bounds != null,
  );
}

/// The paper threshold for a [sensitivity] between 0 and 1. A pixel counts as
/// ink once its darkness (0 = paper, 1 = black) passes this value.
double inkThreshold(double sensitivity) =>
    0.28 - 0.14 * sensitivity.clamp(0.0, 1.0);

const double _band = 0.04;

const List<int> _black = [0x1A, 0x1A, 0x1A];
const List<int> _blue = [0x0D, 0x2E, 0x8C];

/// Makes paper transparent in raw RGBA pixels and returns new RGBA pixels of
/// the same size. Pixels that are already transparent stay transparent.
Uint8List removePaper(
  Uint8List rgba,
  int w,
  int h, {
  double sensitivity = 0.5,
  InkColour colour = InkColour.original,
}) {
  final block = math.max(8, (math.max(w, h) / 24).round());
  final gw = (w + block - 1) ~/ block;
  final gh = (h + block - 1) ~/ block;

  final grids = [
    for (var c = 0; c < 3; c++) _paperGrid(rgba, w, h, c, block, gw, gh),
  ];

  // Bilinear interpolation between block centres.
  final x0 = Int32List(w), x1 = Int32List(w), fx = Float64List(w);
  for (var x = 0; x < w; x++) {
    final gx = ((x + 0.5) / block - 0.5).clamp(0.0, (gw - 1).toDouble());
    x0[x] = gx.floor();
    x1[x] = math.min(x0[x] + 1, gw - 1);
    fx[x] = gx - x0[x];
  }
  final y0 = Int32List(h), y1 = Int32List(h), fy = Float64List(h);
  for (var y = 0; y < h; y++) {
    final gy = ((y + 0.5) / block - 0.5).clamp(0.0, (gh - 1).toDouble());
    y0[y] = gy.floor();
    y1[y] = math.min(y0[y] + 1, gh - 1);
    fy[y] = gy - y0[y];
  }

  final lo = inkThreshold(sensitivity) - _band;
  const span = 2 * _band;
  final out = Uint8List(w * h * 4);
  final n = Float64List(3);

  for (var y = 0; y < h; y++) {
    final ry0 = y0[y] * gw, ry1 = y1[y] * gw, ty = fy[y];
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final srcA = rgba[i + 3] / 255.0;
      if (srcA == 0) continue;

      final tx = fx[x];
      var darkest = 1.0;
      for (var c = 0; c < 3; c++) {
        final g = grids[c];
        final top = g[ry0 + x0[x]] * (1 - tx) + g[ry0 + x1[x]] * tx;
        final bottom = g[ry1 + x0[x]] * (1 - tx) + g[ry1 + x1[x]] * tx;
        final paper = top * (1 - ty) + bottom * ty;
        final v = math.min(1.0, rgba[i + c] / paper);
        n[c] = v;
        if (v < darkest) darkest = v;
      }

      final a = ((1 - darkest - lo) / span).clamp(0.0, 1.0) * srcA;
      if (a <= 0) continue;

      for (var c = 0; c < 3; c++) {
        switch (colour) {
          case InkColour.original:
            // observed = a * ink + (1 - a) * paper(=1)  →  solve for ink.
            final ink = ((n[c] - (1 - a)) / a).clamp(0.0, 1.0);
            out[i + c] = (ink * 255).round();
          case InkColour.black:
            out[i + c] = _black[c];
          case InkColour.blue:
            out[i + c] = _blue[c];
        }
      }
      out[i + 3] = (a * 255).round();
    }
  }
  return out;
}

/// A coarse grid of the paper brightness for one colour channel: the 90th
/// percentile of each block, then spread to neighbours so blocks that are
/// mostly ink (a filled stamp) still get the paper value from around them.
Float64List _paperGrid(
    Uint8List p, int w, int h, int c, int block, int gw, int gh) {
  var grid = Float64List(gw * gh);
  final hist = Int32List(256);
  var global = -1.0;

  for (var gy = 0; gy < gh; gy++) {
    for (var gx = 0; gx < gw; gx++) {
      hist.fillRange(0, 256, 0);
      var count = 0;
      final yEnd = math.min(h, (gy + 1) * block);
      final xEnd = math.min(w, (gx + 1) * block);
      for (var y = gy * block; y < yEnd; y++) {
        for (var x = gx * block; x < xEnd; x++) {
          final i = (y * w + x) * 4;
          if (p[i + 3] >= 128) {
            hist[p[i + c]]++;
            count++;
          }
        }
      }
      var value = -1.0;
      if (count > 0) {
        final target = count * 0.9;
        var acc = 0;
        for (var v = 0; v < 256; v++) {
          acc += hist[v];
          if (acc >= target) {
            value = v.toDouble();
            break;
          }
        }
      }
      grid[gy * gw + gx] = value;
      if (value > global) global = value;
    }
  }

  if (global < 0) global = 255;
  for (var k = 0; k < grid.length; k++) {
    if (grid[k] < 0) grid[k] = global;
  }

  for (var pass = 0; pass < 2; pass++) {
    final next = Float64List(gw * gh);
    for (var gy = 0; gy < gh; gy++) {
      for (var gx = 0; gx < gw; gx++) {
        var m = 0.0;
        for (var dy = -1; dy <= 1; dy++) {
          final yy = gy + dy;
          if (yy < 0 || yy >= gh) continue;
          for (var dx = -1; dx <= 1; dx++) {
            final xx = gx + dx;
            if (xx < 0 || xx >= gw) continue;
            m = math.max(m, grid[yy * gw + xx]);
          }
        }
        next[gy * gw + gx] = m;
      }
    }
    grid = next;
  }

  for (var k = 0; k < grid.length; k++) {
    if (grid[k] < 1) grid[k] = 1;
  }
  return grid;
}

/// Clears small isolated dots (dust, paper grain) and the faint halo that is
/// not next to real ink. Works in place on RGBA pixels.
void removeSpecks(Uint8List rgba, int w, int h, {int? minArea}) {
  final total = w * h;
  final strong = Uint8List(total);
  var anyStrong = false;
  for (var k = 0; k < total; k++) {
    if (rgba[k * 4 + 3] >= 128) {
      strong[k] = 1;
      anyStrong = true;
    }
  }
  if (!anyStrong) return;

  final smallest = minArea ?? math.max(6, (total * 0.00002).round());

  // Label 8-connected groups of strong pixels; drop the small ones.
  final keep = Uint8List(total);
  final seen = Uint8List(total);
  final stack = Int32List(total);
  final members = Int32List(total);
  for (var start = 0; start < total; start++) {
    if (strong[start] == 0 || seen[start] == 1) continue;
    var sp = 0, count = 0;
    stack[sp++] = start;
    seen[start] = 1;
    while (sp > 0) {
      final k = stack[--sp];
      members[count++] = k;
      final x = k % w, y = k ~/ w;
      for (var dy = -1; dy <= 1; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx;
          if (xx < 0 || xx >= w) continue;
          final nk = yy * w + xx;
          if (strong[nk] == 1 && seen[nk] == 0) {
            seen[nk] = 1;
            stack[sp++] = nk;
          }
        }
      }
    }
    if (count >= smallest) {
      for (var m = 0; m < count; m++) {
        keep[members[m]] = 1;
      }
    }
  }

  // Grow what is kept by 2 px so the soft edges of real strokes survive.
  const r = 2;
  final horizontal = Uint8List(total);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var on = 0;
      for (var dx = -r; dx <= r && on == 0; dx++) {
        final xx = x + dx;
        if (xx >= 0 && xx < w && keep[y * w + xx] == 1) on = 1;
      }
      horizontal[y * w + x] = on;
    }
  }
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var on = false;
      for (var dy = -r; dy <= r && !on; dy++) {
        final yy = y + dy;
        if (yy >= 0 && yy < h && horizontal[yy * w + x] == 1) on = true;
      }
      if (!on) {
        final i = (y * w + x) * 4;
        rgba[i] = 0;
        rgba[i + 1] = 0;
        rgba[i + 2] = 0;
        rgba[i + 3] = 0;
      }
    }
  }
}

/// A pixel rectangle.
class InkBounds {
  final int x, y, width, height;
  const InkBounds(this.x, this.y, this.width, this.height);

  @override
  String toString() => 'InkBounds($x, $y, $width x $height)';
}

/// The box around the ink, with a small margin. The outermost 0.2% of ink on
/// each side is ignored so a stray dot does not stretch the box. Null when the
/// image has no visible pixels.
InkBounds? inkBounds(Uint8List rgba, int w, int h,
    {double ignoreFraction = 0.002}) {
  final rows = List<int>.filled(h, 0);
  final cols = List<int>.filled(w, 0);
  var total = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final a = rgba[(y * w + x) * 4 + 3];
      if (a == 0) continue;
      rows[y] += a;
      cols[x] += a;
      total += a;
    }
  }
  if (total == 0) return null;

  final cut = total * ignoreFraction;
  (int, int) range(List<int> v) {
    var acc = 0, lo = 0;
    for (var k = 0; k < v.length; k++) {
      acc += v[k];
      if (acc > cut) {
        lo = k;
        break;
      }
    }
    acc = 0;
    var hi = v.length - 1;
    for (var k = v.length - 1; k >= 0; k--) {
      acc += v[k];
      if (acc > cut) {
        hi = k;
        break;
      }
    }
    return (lo, math.max(lo, hi));
  }

  final (top, bottom) = range(rows);
  final (left, right) = range(cols);
  final pad = math.max(4, (0.03 * math.max(right - left, bottom - top)).round());
  final x0 = math.max(0, left - pad);
  final y0 = math.max(0, top - pad);
  final x1 = math.min(w - 1, right + pad);
  final y1 = math.min(h - 1, bottom + pad);
  return InkBounds(x0, y0, x1 - x0 + 1, y1 - y0 + 1);
}

/// True when the encoded image already has a see-through background (for
/// example a signature PNG made on a computer), so it needs no cleaning.
bool imageHasTransparency(Uint8List bytes) {
  // JPEG never has transparency; skip decoding it.
  if (bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8) return false;
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return false;
  final src = _toRgba8(_limitSide(decoded, 512));
  final p = src.getBytes(order: img.ChannelOrder.rgba);
  var clear = 0;
  final count = src.width * src.height;
  for (var k = 0; k < count; k++) {
    if (p[k * 4 + 3] < 200) clear++;
  }
  return clear > count * 0.01;
}

/// Input for [prepareUploadImage]. Sendable to another isolate.
class UploadImageRequest {
  final Uint8List bytes;
  final int maxSide;

  /// The server rejects files over 1 MB; stay safely below.
  final int maxBytes;

  const UploadImageRequest({
    required this.bytes,
    this.maxSide = 1000,
    this.maxBytes = 950 * 1024,
  });
}

/// An encoded image ready to upload.
class UploadImage {
  final Uint8List bytes;

  /// 'png' or 'jpg'.
  final String extension;
  final int width;
  final int height;

  const UploadImage(this.bytes, this.extension, this.width, this.height);
}

/// Encodes an edited image for upload: PNG (keeps transparency) when it fits
/// under [UploadImageRequest.maxBytes]; otherwise JPEG for opaque images, or a
/// smaller PNG for transparent ones.
UploadImage prepareUploadImage(UploadImageRequest request) {
  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) {
    throw const FormatException('Could not read the image');
  }
  var image = _toRgba8(_limitSide(decoded, request.maxSide));
  final transparent = _hasClearPixels(image);

  while (true) {
    final png = img.encodePng(image, level: 6);
    if (png.length <= request.maxBytes) {
      return UploadImage(png, 'png', image.width, image.height);
    }
    if (!transparent) {
      for (final quality in const [92, 85, 75]) {
        final jpg = img.encodeJpg(image, quality: quality);
        if (jpg.length <= request.maxBytes) {
          return UploadImage(jpg, 'jpg', image.width, image.height);
        }
      }
    }
    if (math.max(image.width, image.height) <= 200) {
      return UploadImage(png, 'png', image.width, image.height);
    }
    image = img.copyResize(image,
        width: (image.width * 0.8).round(),
        height: (image.height * 0.8).round(),
        interpolation: img.Interpolation.average);
  }
}

bool _hasClearPixels(img.Image image) {
  final p = image.getBytes(order: img.ChannelOrder.rgba);
  for (var k = 3; k < p.length; k += 4) {
    if (p[k] < 250) return true;
  }
  return false;
}

/// 8-bit RGBA, no palette, so raw bytes are always 4 per pixel.
img.Image _toRgba8(img.Image src) {
  if (src.format == img.Format.uint8 &&
      src.numChannels == 4 &&
      !src.hasPalette) {
    return src;
  }
  return src.convert(format: img.Format.uint8, numChannels: 4);
}

img.Image _limitSide(img.Image src, int maxSide) {
  final longest = math.max(src.width, src.height);
  if (longest <= maxSide) return src;
  final scale = maxSide / longest;
  return img.copyResize(src,
      width: math.max(1, (src.width * scale).round()),
      height: math.max(1, (src.height * scale).round()),
      interpolation: img.Interpolation.average);
}

img.Image _fromRgba(Uint8List rgba, int w, int h) => img.Image.fromBytes(
      width: w,
      height: h,
      bytes: rgba.buffer,
      bytesOffset: rgba.offsetInBytes,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
