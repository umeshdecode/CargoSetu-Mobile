import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cargo_setu/company/image_editing/ink_cleaner.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart' show Trans;

/// Which company image is being edited. Decides the frame shapes on offer,
/// the saved size and whether the paper background is removed.
enum CompanyImageKind {
  logo(
    title: 'Adjust logo',
    fileStem: 'logo',
    removesPaper: false,
    captureLongSide: 900,
    uploadMaxSide: 900,
    hint: 'Drag to move, pinch or use + / − to zoom. '
        'Everything inside the frame is saved.',
    shapes: [('Original', null), ('Square', 1.0), ('Wide 2:1', 2.0)],
  ),
  seal(
    title: 'Adjust seal / stamp',
    fileStem: 'seal',
    removesPaper: true,
    captureLongSide: 1400,
    uploadMaxSide: 1000,
    hint: 'Fit the stamp inside the frame. '
        'Next, the paper behind it is removed.',
    shapes: [('Original', null), ('Square', 1.0)],
  ),
  signature(
    title: 'Adjust signature',
    fileStem: 'signature',
    removesPaper: true,
    captureLongSide: 1400,
    uploadMaxSide: 1000,
    hint: 'Fit the signature inside the frame. '
        'Next, the paper behind it is removed.',
    shapes: [('Original', null), ('Wide 3:1', 3.0), ('Wide 2:1', 2.0)],
  );

  const CompanyImageKind({
    required this.title,
    required this.fileStem,
    required this.removesPaper,
    required this.captureLongSide,
    required this.uploadMaxSide,
    required this.hint,
    required this.shapes,
  });

  final String title;
  final String fileStem;

  /// Signature and seal photos get a second step that clears the paper.
  final bool removesPaper;

  /// Longest side, in pixels, of the image cut out of the frame.
  final int captureLongSide;
  final int uploadMaxSide;
  final String hint;

  /// Frame shapes: label and width/height ratio (null = the image's own).
  final List<(String, double?)> shapes;
}

/// Full-screen editor for a picked logo, seal/stamp or signature.
///
/// Step 1: crop, move, zoom, rotate and straighten inside a frame.
/// Step 2 (seal and signature): remove the paper background, choose the ink
/// colour and trim to the ink.
///
/// Returns the edited image as a new file ready to upload, or null when the
/// user backs out.
class CompanyImageEditorScreen extends StatefulWidget {
  final File source;
  final CompanyImageKind kind;

  const CompanyImageEditorScreen({
    super.key,
    required this.source,
    required this.kind,
  });

  static Future<File?> open(
    BuildContext context, {
    required File source,
    required CompanyImageKind kind,
  }) {
    return Navigator.of(context).push<File>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CompanyImageEditorScreen(source: source, kind: kind),
      ),
    );
  }

  @override
  State<CompanyImageEditorScreen> createState() =>
      _CompanyImageEditorScreenState();
}

class _CompanyImageEditorScreenState extends State<CompanyImageEditorScreen> {
  static const double _minZoom = 0.3;
  static const double _maxZoom = 8;

  final GlobalKey _frameKey = GlobalKey();

  ui.Image? _image;
  Uint8List? _sourceBytes;
  String? _loadError;

  // ─── Step 1: frame ───────────────────────────────────────
  int _step = 0;
  double? _shape; // width / height; null = image's own
  int _quarterTurns = 0;
  double _tilt = 0; // degrees
  double _zoom = 1;
  Offset _offset = Offset.zero;
  Size _frameSize = Size.zero;

  double _gestureStartZoom = 1;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureStartFocal = Offset.zero;

  // ─── Step 2: paper removal ───────────────────────────────
  Uint8List? _framed;
  InkCleanResult? _cleaned;
  bool _cleaning = false;
  String? _cleanError;
  bool _removePaper = true;
  bool _removePaperTouched = false;
  double _sensitivity = 0.5;
  InkColour _inkColour = InkColour.original;
  bool _trim = true;
  bool _showOriginal = false;
  bool _onWhite = false;
  int _cleanJob = 0;
  Timer? _debounce;

  bool _saving = false;

  CompanyImageKind get _kind => widget.kind;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bytes = await widget.source.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _sourceBytes = bytes;
        _image = frame.image;
      });
      if (_kind.removesPaper) {
        // A PNG that is already see-through (made on a computer) needs no cleaning.
        final transparent = await compute(imageHasTransparency, bytes);
        if (mounted && transparent && !_removePaperTouched) {
          setState(() => _removePaper = false);
        }
      }
    } catch (e) {
      debugPrint('Image editor: could not open image: $e');
      if (mounted) {
        setState(() => _loadError = 'This image could not be opened. '
            'Please pick a JPG or PNG photo.');
      }
    }
  }

  // ─── Geometry ────────────────────────────────────────────
  bool get _sideways => _quarterTurns.isOdd;

  double get _angle => _quarterTurns * math.pi / 2 + _tilt * math.pi / 180;

  /// Width / height of the image as it currently faces.
  double get _imageAspect {
    final image = _image!;
    return _sideways
        ? image.height / image.width
        : image.width / image.height;
  }

  Size _fitFrame(BoxConstraints c) {
    final maxW = math.max(40.0, c.maxWidth - 32);
    final maxH = math.max(40.0, c.maxHeight - 32);
    final aspect = _shape ?? _imageAspect;
    var w = maxW;
    var h = w / aspect;
    if (h > maxH) {
      h = maxH;
      w = h * aspect;
    }
    return Size(w, h);
  }

  /// Scale at zoom 1 so the whole (turned) image fits inside the frame.
  double _baseScale(Size frame) {
    final image = _image!;
    final w = _sideways ? image.height : image.width;
    final h = _sideways ? image.width : image.height;
    return math.min(frame.width / w, frame.height / h);
  }

  void _resetFrame() {
    setState(() {
      _zoom = 1;
      _offset = Offset.zero;
      _tilt = 0;
    });
  }

  void _turn(int by) {
    setState(() {
      _quarterTurns = (_quarterTurns + by) % 4;
      _offset = Offset.zero;
    });
  }

  void _zoomBy(double factor) {
    setState(() => _zoom = (_zoom * factor).clamp(_minZoom, _maxZoom));
  }

  void _nudge(double dx, double dy) {
    final step = math.max(4.0, _frameSize.shortestSide * 0.03);
    setState(() => _offset += Offset(dx * step, dy * step));
  }

  // ─── Capture what is inside the frame ────────────────────
  Future<Uint8List> _captureFrame() async {
    final boundary =
        _frameKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final longest = math.max(_frameSize.width, _frameSize.height);
    final ratio = _kind.captureLongSide / math.max(1.0, longest);
    final image = await boundary.toImage(pixelRatio: ratio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not read the edited image');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _next() async {
    if (_saving) return;
    if (!_kind.removesPaper) {
      await _save();
      return;
    }
    try {
      final framed = await _captureFrame();
      if (!mounted) return;
      setState(() {
        _framed = framed;
        _cleaned = null;
        _cleanError = null;
        _showOriginal = false;
        _step = 1;
      });
      if (_removePaper) _runClean();
    } catch (e) {
      _showError('Could not prepare the image. Please try again.'.tr);
      debugPrint('Image editor: capture failed: $e');
    }
  }

  // ─── Paper removal ───────────────────────────────────────
  InkCleanRequest _cleanRequest() => InkCleanRequest(
        bytes: _framed!,
        sensitivity: _sensitivity,
        colour: _inkColour,
        trim: _trim,
        maxSide: _kind.uploadMaxSide,
      );

  void _scheduleClean() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _runClean);
  }

  Future<void> _runClean() async {
    if (_framed == null || !_removePaper) return;
    final job = ++_cleanJob;
    setState(() {
      _cleaning = true;
      _cleanError = null;
    });
    try {
      final result = await compute(cleanInkImage, _cleanRequest());
      if (!mounted || job != _cleanJob) return;
      setState(() {
        _cleaned = result;
        _cleaning = false;
      });
    } catch (e) {
      debugPrint('Image editor: cleaning failed: $e');
      if (!mounted || job != _cleanJob) return;
      setState(() {
        _cleaning = false;
        _cleanError = 'Could not remove the background from this photo.'.tr;
      });
    }
  }

  // ─── Save ────────────────────────────────────────────────
  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      Uint8List bytes;
      if (_step == 0) {
        bytes = await _captureFrame();
      } else if (_removePaper) {
        _debounce?.cancel();
        // Use the preview when it matches the current settings; otherwise
        // run the cleaning once more with them.
        bytes = (!_cleaning && _cleaned != null)
            ? _cleaned!.png
            : (await compute(cleanInkImage, _cleanRequest())).png;
      } else {
        bytes = _framed!;
      }

      final upload = await compute(
        prepareUploadImage,
        UploadImageRequest(bytes: bytes, maxSide: _kind.uploadMaxSide),
      );
      final dir = await Directory.systemTemp.createTemp('company_image_');
      final file = File('${dir.path}/${_kind.fileStem}_'
          '${DateTime.now().millisecondsSinceEpoch}.${upload.extension}');
      await file.writeAsBytes(upload.bytes, flush: true);

      if (!mounted) return;
      Navigator.of(context).pop(file);
    } catch (e) {
      debugPrint('Image editor: save failed: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      _showError('Could not save the image. Please try again.'.tr);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  // ─── Build ───────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final last = !_kind.removesPaper || _step == 1;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step == 1) setState(() => _step = 0);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF1E293B),
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          title: Text(
            _step == 0 ? _kind.title.tr : 'Clean background'.tr,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_image != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _saving
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      )
                    : TextButton(
                        onPressed: last ? _save : _next,
                        child: Text(
                          last ? 'Done'.tr : 'Next'.tr,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ),
              ),
          ],
        ),
        body: _loadError != null
            ? _message(_loadError!)
            : _image == null
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.white))
                : Column(
                    children: [
                      Expanded(
                        child: _step == 0 ? _frameArea() : _cleanPreview(),
                      ),
                      _panel(_step == 0 ? _frameControls() : _cleanControls()),
                    ],
                  ),
      ),
    );
  }

  Widget _message(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 15)),
        ),
      );

  Widget _panel(Widget child) => Container(
        width: double.infinity,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.42,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: child,
          ),
        ),
      );

  // ─── Step 1 UI ───────────────────────────────────────────
  Widget _frameArea() {
    return LayoutBuilder(builder: (context, constraints) {
      final frame = _fitFrame(constraints);
      _frameSize = frame;
      final base = _baseScale(frame);
      final image = _image!;

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: (d) {
          _gestureStartZoom = _zoom;
          _gestureStartOffset = _offset;
          _gestureStartFocal = d.localFocalPoint;
        },
        onScaleUpdate: (d) {
          setState(() {
            _zoom = (_gestureStartZoom * d.scale).clamp(_minZoom, _maxZoom);
            _offset =
                _gestureStartOffset + (d.localFocalPoint - _gestureStartFocal);
          });
        },
        onDoubleTap: _resetFrame,
        child: Center(
          child: SizedBox(
            width: frame.width,
            height: frame.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Shows which parts will be see-through. Not saved.
                const CustomPaint(painter: _CheckerPainter()),
                RepaintBoundary(
                  key: _frameKey,
                  child: ClipRect(
                    child: OverflowBox(
                      minWidth: 0,
                      minHeight: 0,
                      maxWidth: double.infinity,
                      maxHeight: double.infinity,
                      child: Transform.translate(
                        offset: _offset,
                        child: Transform.rotate(
                          angle: _angle,
                          child: Transform.scale(
                            scale: _zoom,
                            child: SizedBox(
                              width: image.width * base,
                              height: image.height * base,
                              child: RawImage(
                                image: image,
                                fit: BoxFit.fill,
                                filterQuality: FilterQuality.high,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const IgnorePointer(
                  child: CustomPaint(painter: _FrameGuidePainter()),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _frameControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_kind.hint,
            style: const TextStyle(
                fontSize: 12.5, color: AppColors.textSecondary, height: 1.35)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final (label, ratio) in _kind.shapes)
              ChoiceChip(
                label: Text(label),
                selected: _shape == ratio,
                onSelected: (_) => setState(() {
                  _shape = ratio;
                  _offset = Offset.zero;
                }),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _tool(Icons.rotate_left, 'Turn left', () => _turn(-1)),
            _tool(Icons.rotate_right, 'Turn right', () => _turn(1)),
            _tool(Icons.zoom_out, 'Zoom out', () => _zoomBy(1 / 1.15)),
            _tool(Icons.zoom_in, 'Zoom in', () => _zoomBy(1.15)),
            _tool(Icons.fit_screen, 'Reset', _resetFrame),
          ],
        ),
        Row(
          children: [
            const Icon(Icons.straighten, size: 20, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Text('Straighten'.tr,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Expanded(
              child: Slider(
                value: _tilt,
                min: -30,
                max: 30,
                divisions: 120,
                label: '${_tilt.toStringAsFixed(1)}°',
                onChanged: (v) => setState(() => _tilt = v),
              ),
            ),
          ],
        ),
        Row(
          children: [
            const Icon(Icons.open_with, size: 20, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Text('Move'.tr,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const Spacer(),
            _tool(Icons.keyboard_arrow_left, 'Move left', () => _nudge(-1, 0)),
            _tool(Icons.keyboard_arrow_up, 'Move up', () => _nudge(0, -1)),
            _tool(Icons.keyboard_arrow_down, 'Move down', () => _nudge(0, 1)),
            _tool(Icons.keyboard_arrow_right, 'Move right', () => _nudge(1, 0)),
          ],
        ),
      ],
    );
  }

  Widget _tool(IconData icon, String tooltip, VoidCallback onPressed) {
    return IconButton(
      icon: Icon(icon, color: AppColors.primaryBlue),
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.primaryBlueLight,
      ),
    );
  }

  // ─── Step 2 UI ───────────────────────────────────────────
  Widget _cleanPreview() {
    final showCleaned = _removePaper && !_showOriginal;
    final bytes = showCleaned ? _cleaned?.png : _framed;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (_removePaper)
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _darkChip('Cleaned'.tr, !_showOriginal,
                    () => setState(() => _showOriginal = false)),
                _darkChip('Original photo'.tr, _showOriginal,
                    () => setState(() => _showOriginal = true)),
                _darkChip(_onWhite ? 'On white page'.tr : 'See-through'.tr, true,
                    () => setState(() => _onWhite = !_onWhite)),
              ],
            ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!_onWhite) const CustomPaint(painter: _CheckerPainter()),
                  if (bytes != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Image.memory(
                        bytes,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  if (showCleaned && _cleaning)
                    const Align(
                      alignment: Alignment.topCenter,
                      child: LinearProgressIndicator(minHeight: 3),
                    ),
                  if (showCleaned && bytes == null && !_cleaning)
                    const Center(child: CircularProgressIndicator()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _darkChip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: AppColors.primaryBlue,
      backgroundColor: Colors.white,
    );
  }

  Widget _cleanControls() {
    final noInk = _removePaper &&
        _cleaned != null &&
        !_cleaned!.inkFound &&
        !_cleaning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _removePaper,
          title: Text('Remove paper background'.tr,
              style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            _kind == CompanyImageKind.signature
                ? 'Keeps only the signature ink, so it sits cleanly on your documents'.tr
                : 'Keeps only the stamp, so it sits cleanly on your documents'.tr,
            style: const TextStyle(fontSize: 12),
          ),
          onChanged: (v) {
            setState(() {
              _removePaper = v;
              _removePaperTouched = true;
              _showOriginal = false;
            });
            if (v && _cleaned == null) _runClean();
          },
        ),
        if (_cleanError != null)
          _notice(_cleanError!, AppColors.error),
        if (noInk)
          _notice(
              'No ink found. Move the slider towards "More ink", '
              'or go back and frame the signature more closely.',
              AppColors.warning),
        if (_removePaper) ...[
          const SizedBox(height: 4),
          Text('Sensitivity'.tr,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          Row(
            children: [
              Text('Less ink'.tr,
                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              Expanded(
                child: Slider(
                  value: _sensitivity,
                  divisions: 20,
                  onChanged: (v) {
                    setState(() => _sensitivity = v);
                    _scheduleClean();
                  },
                ),
              ),
              Text('More ink'.tr,
                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
            ],
          ),
          Text('Ink colour'.tr,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final (label, colour) in const [
                ('As photographed', InkColour.original),
                ('Black', InkColour.black),
                ('Blue', InkColour.blue),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _inkColour == colour,
                  onSelected: (_) {
                    setState(() => _inkColour = colour);
                    _scheduleClean();
                  },
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _trim,
            title: Text('Trim empty space'.tr,
                style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('Crops close around the ink'.tr,
                style: TextStyle(fontSize: 12)),
            onChanged: (v) {
              setState(() => _trim = v);
              _scheduleClean();
            },
          ),
        ],
      ],
    );
  }

  Widget _notice(String text, Color colour) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colour.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text, style: TextStyle(fontSize: 12.5, color: colour)),
      );
}

/// Grey and white squares, the usual sign for "see-through".
class _CheckerPainter extends CustomPainter {
  const _CheckerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 10.0;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final grey = Paint()..color = const Color(0xFFE2E8F0);
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        if (((x / cell).floor() + (y / cell).floor()).isOdd) {
          canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), grey);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Frame border and rule-of-thirds lines. Not saved.
class _FrameGuidePainter extends CustomPainter {
  const _FrameGuidePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var k = 1; k < 3; k++) {
      final x = size.width * k / 3;
      final y = size.height * k / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = AppColors.primaryBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
