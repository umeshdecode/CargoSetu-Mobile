import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'price_breakup_card.dart' show inr;

/// Sticky bottom bar on a load or truck: the amount with -/+ steps, whether it books at once,
/// and a swipe button to confirm.
class BidBar extends StatefulWidget {
  final double initialAmount;
  final double? askingPrice;
  final bool instantBook;
  /// The poster fixed the price: no -/+ and no typing, only "Book at ₹X".
  final bool fixedPrice;
  final int step;
  final double? minBid;
  final double? maxBid;
  final double? platformFee;
  final bool busy;
  final ValueChanged<double>? onAmountChanged;
  final ValueChanged<double> onConfirm;

  const BidBar({
    super.key,
    required this.initialAmount,
    required this.onConfirm,
    this.askingPrice,
    this.instantBook = false,
    this.fixedPrice = false,
    this.step = 100,
    this.minBid,
    this.maxBid,
    this.platformFee,
    this.busy = false,
    this.onAmountChanged,
  });

  @override
  State<BidBar> createState() => _BidBarState();
}

class _BidBarState extends State<BidBar> {
  late double _amount;

  @override
  void initState() {
    super.initState();
    _amount = widget.initialAmount;
  }

  /// Only the exact asking price books at once. Any other amount is an offer the poster
  /// accepts, counters or rejects.
  bool get _atAsking => widget.askingPrice != null && _amount == widget.askingPrice!;
  bool get _booksNow => widget.instantBook && _atAsking;
  bool get _locked => widget.fixedPrice && widget.askingPrice != null;

  void _set(double v) {
    final min = widget.minBid ?? 1;
    final max = widget.maxBid ?? 10000000;
    final next = v.clamp(min, max).toDouble();
    if (next == _amount) return;
    setState(() => _amount = next);
    widget.onAmountChanged?.call(next);
  }

  Future<void> _typeAmount() async {
    final ctrl = TextEditingController(text: _amount.toStringAsFixed(0));
    final typed = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Enter your rate'.tr),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(prefixText: '₹ ', helperText: _limitsText()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text('Cancel'.tr)),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(double.tryParse(ctrl.text)),
            child: Text('Done'.tr),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (typed != null && typed > 0) _set(typed);
  }

  String? _limitsText() {
    if (widget.minBid == null || widget.maxBid == null) return null;
    return 'Between @min and @max'.trParams({'min': inr(widget.minBid!), 'max': inr(widget.maxBid!)});
  }

  @override
  Widget build(BuildContext context) {
    final fee = widget.platformFee;
    final canDown = widget.minBid == null || _amount - widget.step >= widget.minBid!;
    final canUp = widget.maxBid == null || _amount + widget.step <= widget.maxBid!;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(color: const Color(0xFF0F172A).withValues(alpha: 0.10), blurRadius: 16, offset: const Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fee != null && fee > 0)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: const BoxDecoration(
                  color: Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Text(
                  'Platform fee @fee'.trParams({'fee': inr(fee)}),
                  key: const ValueKey('bid-bar-fee'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                    decoration: BoxDecoration(
                      color: _booksNow ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _booksNow ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            if (!_locked)
                              _stepButton(Icons.remove, canDown ? () => _set(_amount - widget.step) : null, 'bid-minus'),
                            Expanded(
                              child: InkWell(
                                onTap: _locked ? null : _typeAmount,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Text(
                                    inr(_amount),
                                    key: const ValueKey('bid-amount'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)),
                                  ),
                                ),
                              ),
                            ),
                            if (!_locked)
                              _stepButton(Icons.add, canUp ? () => _set(_amount + widget.step) : null, 'bid-plus'),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(_booksNow ? Icons.emoji_events : Icons.schedule,
                                size: 16, color: _booksNow ? const Color(0xFF15803D) : const Color(0xFF64748B)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _booksNow
                                    ? (_locked ? 'Fixed price: book instantly at this rate'.tr : 'Book instantly at this rate'.tr)
                                    : _locked
                                        ? 'Fixed price: the poster will confirm your booking'.tr
                                        : (widget.askingPrice != null && !_atAsking
                                            ? 'Not the posted rate: the poster will accept, counter or reject'.tr
                                            : 'The poster will review your offer'.tr),
                                key: const ValueKey('bid-hint'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _booksNow ? const Color(0xFF15803D) : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwipeToConfirm(
                    key: const ValueKey('bid-swipe'),
                    label: _booksNow || (_locked && _atAsking)
                        ? (_booksNow ? 'Book at @amount' : 'Request booking at @amount').trParams({'amount': inr(_amount)})
                        : 'Send offer @amount'.trParams({'amount': inr(_amount)}),
                    color: _booksNow ? const Color(0xFF16A34A) : AppColors.primaryBlue,
                    busy: widget.busy,
                    onConfirmed: () => widget.onConfirm(_amount),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepButton(IconData icon, VoidCallback? onTap, String key) {
    return SizedBox(
      width: 48,
      height: 48,
      child: OutlinedButton(
        key: ValueKey(key),
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
          side: const BorderSide(color: Color(0xFFCBD5E1)),
          backgroundColor: Colors.white,
        ),
        child: Icon(icon, color: const Color(0xFF0F172A)),
      ),
    );
  }
}

/// A button the user drags from left to right to confirm. A tap does nothing on its own,
/// so a booking is never made by an accidental touch.
class SwipeToConfirm extends StatefulWidget {
  final String label;
  final Color color;
  final bool busy;
  final VoidCallback onConfirmed;

  const SwipeToConfirm({super.key, required this.label, required this.onConfirmed, this.color = AppColors.primaryBlue, this.busy = false});

  @override
  State<SwipeToConfirm> createState() => _SwipeToConfirmState();
}

class _SwipeToConfirmState extends State<SwipeToConfirm> {
  double _drag = 0;

  @override
  Widget build(BuildContext context) {
    const height = 56.0;
    const knob = 64.0;
    return LayoutBuilder(builder: (context, c) {
      final maxDrag = (c.maxWidth - knob - 8).clamp(0.0, double.infinity);
      return Semantics(
        button: true,
        label: widget.label,
        onTap: widget.busy ? null : widget.onConfirmed,
        child: Container(
          height: height,
          decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(14)),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Center(
                child: widget.busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Padding(
                        padding: const EdgeInsets.only(left: knob),
                        child: Text(widget.label,
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
              ),
              Positioned(
                left: 4 + _drag,
                child: GestureDetector(
                  key: const ValueKey('swipe-knob'),
                  onHorizontalDragUpdate: widget.busy
                      ? null
                      : (d) => setState(() => _drag = (_drag + d.delta.dx).clamp(0.0, maxDrag)),
                  onHorizontalDragEnd: widget.busy
                      ? null
                      : (_) {
                          final done = maxDrag > 0 && _drag >= maxDrag * 0.8;
                          setState(() => _drag = 0);
                          if (done) widget.onConfirmed();
                        },
                  child: Container(
                    width: knob,
                    height: height - 8,
                    decoration: BoxDecoration(
                      color: Color.lerp(widget.color, Colors.black, 0.25),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.keyboard_double_arrow_right, color: Colors.white, size: 30),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
