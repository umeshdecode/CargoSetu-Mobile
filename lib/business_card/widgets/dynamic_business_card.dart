import 'package:cargo_setu/business_card/model/card_config_model.dart';
import 'package:cargo_setu/widgets/api_image.dart';
import 'package:flutter/material.dart';

/// Every field a card can show, in display order — a [CardConfigModel]
/// selects which of these are actually visible via [CardConfigModel.visibleFields].
const List<(String code, IconData icon)> kCardFieldOrder = [
  ('PHONE', Icons.phone_outlined),
  ('EMAIL', Icons.email_outlined),
  ('CITY', Icons.location_on_outlined),
  ('WEBSITE', Icons.language),
];

/// Size the card is designed at; it is scaled to fit wherever it is shown.
const double kCardDesignWidth = 340;
const double kCardDesignHeight = 212.5;

/// Display name for a template code, for the picker UI.
String cardTemplateLabel(String template) {
  switch (template) {
    case kTemplateBordered:
      return 'Bordered';
    case kTemplateBlock:
      return 'Bold Block';
    case kTemplateWave:
      return 'Wave';
    case kTemplateSplit:
      return 'Split';
    case kTemplateDiagonal:
    default:
      return 'Diagonal';
  }
}

/// The visiting-card widget itself — fed company data + the company's config,
/// or a staff member's own data + their personal config. Wrap in a
/// `RepaintBoundary` (see [CardCaptureMixin]) to capture it as PNG.
///
/// Renders one of three layouts (picked via [CardConfigModel.template]),
/// each taking cues from common print business-card templates.
class DynamicBusinessCard extends StatelessWidget {
  const DynamicBusinessCard({super.key, required this.config});

  final CardConfigModel config;

  Color get _accentColor {
    final hex = config.accentColor.replaceFirst('#', '');
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return const Color(0xFF1E293B);
    return Color(hex.length == 6 ? 0xFF000000 | value : value);
  }

  String? _valueFor(String code) {
    switch (code) {
      case 'EMAIL':
        return config.email;
      case 'PHONE':
        return config.phone == null ? null : _formatPhone(config.phone!);
      case 'CITY':
        return config.city == null ? null : '${config.city}${config.state != null ? ", ${config.state}" : ""}';
      case 'WEBSITE':
        return config.website;
      default:
        return null;
    }
  }

  List<(IconData, String)> get _fields => [
    for (final field in kCardFieldOrder)
      if (config.visibleFields.contains(field.$1) && _hasValue(_valueFor(field.$1))) (field.$2, _valueFor(field.$1)!),
  ];

  @override
  Widget build(BuildContext context) {
    switch (config.template) {
      case kTemplateBordered:
        return _buildBordered(context);
      case kTemplateBlock:
        return _buildBlock(context);
      case kTemplateWave:
        return _buildWave(context);
      case kTemplateSplit:
        return _buildSplit(context);
      case kTemplateDiagonal:
      default:
        return _buildDiagonal(context);
    }
  }

  // ── DIAGONAL — diagonal accent band behind a circular logo badge ───────

  Widget _buildDiagonal(BuildContext context) {
    final accent = _accentColor;
    final name = config.name;
    final logo = config.logoUrl;

    return _cardShell(
      background: Colors.white,
      child: Stack(
        children: [
          Positioned(
            right: -115,
            top: -95,
            child: Transform.rotate(angle: -0.45, child: Container(width: 260, height: 170, color: accent)),
          ),
          Positioned(
            right: -145,
            top: -4,
            child: Transform.rotate(
              angle: -0.45,
              child: Container(width: 260, height: 46, color: accent.withValues(alpha: 0.45)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [_logoBadge(accent, logo, name, size: 40), const Spacer()],
                ),
                const SizedBox(height: 8),
                // Keep the name clear of the accent band on the right.
                Padding(
                  padding: const EdgeInsets.only(right: 70),
                  child: Text(
                    name.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.3,
                      color: Color(0xFF0F172A),
                      height: 1.1,
                    ),
                  ),
                ),
                if (_hasValue(config.subtitle)) ...[
                  const SizedBox(height: 3),
                  Text(
                    config.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: accent, letterSpacing: 0.6),
                  ),
                ],
                const SizedBox(height: 6),
                Container(height: 2.5, width: 36, color: accent),
                const Spacer(),
                Wrap(
                  spacing: 14,
                  runSpacing: 5,
                  children: [for (final f in _fields) _chip(accent, f.$1, f.$2, light: false)],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── BORDERED — white card, thick accent frame, logo top-left ───────────

  Widget _buildBordered(BuildContext context) {
    final accent = _accentColor;
    final name = config.name;
    final logo = config.logoUrl;

    return _cardShell(
      background: Colors.white,
      border: Border.all(color: accent, width: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _logoBadge(accent, logo, name, size: 42, square: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                      ),
                      if (_hasValue(config.subtitle)) ...[
                        const SizedBox(height: 2),
                        Text(
                          config.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const Spacer(),
            Container(height: 1, color: const Color(0xFFE2E8F0)),
            const SizedBox(height: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final f in _fields) _row(accent, f.$1, f.$2, light: false)],
            ),
          ],
        ),
      ),
    );
  }

  // ── BLOCK — full solid-color background, bold and simple ───────────────

  Widget _buildBlock(BuildContext context) {
    final accent = _accentColor;
    final name = config.name;
    final logo = config.logoUrl;

    return _cardShell(
      background: accent,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _logoBadge(accent, logo, name, size: 50, whiteBg: true),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  if (_hasValue(config.subtitle)) ...[
                    const SizedBox(height: 2),
                    Text(
                      config.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                  const Spacer(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final f in _fields) _row(accent, f.$1, f.$2, light: true)],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── WAVE — white card, curved color band across the bottom ─────────────

  Widget _buildWave(BuildContext context) {
    final accent = _accentColor;
    final name = config.name;
    final logo = config.logoUrl;

    return _cardShell(
      background: Colors.white,
      child: Stack(
        children: [
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.bottomCenter,
              heightFactor: 0.62,
              child: ClipPath(
                clipper: const _WaveClipper(),
                child: Container(color: accent),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _logoBadge(accent, logo, name, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                          ),
                          if (_hasValue(config.subtitle))
                            Text(
                              config.subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: accent),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final f in _fields) _row(accent, f.$1, f.$2, light: true)],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── SPLIT — bold diagonal-cut color band across the top ────────────────

  Widget _buildSplit(BuildContext context) {
    final accent = _accentColor;
    final name = config.name;
    final logo = config.logoUrl;

    return _cardShell(
      background: Colors.white,
      child: Stack(
        children: [
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.topCenter,
              heightFactor: 0.6,
              child: ClipPath(
                clipper: const _SplitClipper(),
                child: Container(color: accent),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [_logoBadge(accent, logo, name, size: 44, whiteBg: true), const Spacer()],
                ),
                const SizedBox(height: 8),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                if (_hasValue(config.subtitle))
                  Text(
                    config.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final f in _fields) _row(accent, f.$1, f.$2, light: false)],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Shared pieces ───────────────────────────────────────────────────────

  /// The card is always laid out at [kCardDesignWidth] x [kCardDesignHeight]
  /// and then scaled to whatever space it gets, so a small template thumbnail
  /// looks like a shrunk copy of the full card instead of overflowing. System
  /// font scaling is ignored inside the card: it is a fixed printed design.
  Widget _cardShell({required Color background, Border? border, required Widget child}) {
    return AspectRatio(
      aspectRatio: kCardDesignWidth / kCardDesignHeight,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: kCardDesignWidth,
          height: kCardDesignHeight,
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  decoration: BoxDecoration(color: background, border: border, borderRadius: BorderRadius.circular(18)),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _logoBadge(
    Color accent,
    String? logo,
    String name, {
    required double size,
    bool square = false,
    bool whiteBg = false,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: square ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: square ? BorderRadius.circular(size * 0.26) : null,
        border: Border.all(color: whiteBg ? Colors.white : accent, width: 2),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: ClipRRect(
        borderRadius: square ? BorderRadius.circular(size * 0.22) : BorderRadius.circular(size),
        child: (logo != null && logo.isNotEmpty)
            ? ApiImage(logo, fit: BoxFit.cover, fallback: const Icon(Icons.business, size: 20))
            : Center(
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'C',
                  style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w800, color: accent),
                ),
              ),
      ),
    );
  }

  bool _hasValue(String? v) => v != null && v.trim().isNotEmpty;

  static String _formatPhone(String phone) {
    if (phone.startsWith('+')) return phone;
    if (phone.length >= 10) return '+$phone';
    return phone;
  }

  Widget _chip(Color accent, IconData icon, String text, {required bool light}) {
    return ConstrainedBox(
      // Two chips (plus the 14px Wrap spacing) must fit on one 304px row.
      constraints: const BoxConstraints(maxWidth: 145),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, size: 10.5, color: accent),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Color accent, IconData icon, String text, {required bool light}) {
    final textColor = light ? Colors.white.withValues(alpha: 0.9) : const Color(0xFF475569);
    final iconColor = light ? Colors.white : accent;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 12, color: iconColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: textColor, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// A gentle upward dip across the top edge — the colored footer band in the
/// WAVE template.
class _WaveClipper extends CustomClipper<Path> {
  const _WaveClipper();

  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height * 0.25)
      ..quadraticBezierTo(size.width * 0.5, -size.height * 0.3, size.width, size.height * 0.25)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// A straight diagonal cut across the top band — the colored header shape in
/// the SPLIT template.
class _SplitClipper extends CustomClipper<Path> {
  const _SplitClipper();

  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height * 0.85)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
