import 'dart:async';

import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' show Trans;

/// Text field that suggests cities, states, countries or areas as the user types.
/// Uses [LocationService.searchPlaces] (Photon / OpenStreetMap plus India Post for areas
/// and PIN codes; no API key). Typing is debounced so only the final text is searched.
/// The typed text is kept even when nothing is picked, so unknown places still work.
class LocationSearchField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final PlaceKind kind;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final IconData? icon;
  final bool required;
  final bool optional;

  /// City used to narrow area searches.
  final String? Function()? near;
  final ValueChanged<LocationSuggestion>? onSelected;
  final ValueChanged<String>? onChanged;

  const LocationSearchField({
    super.key,
    required this.label,
    required this.controller,
    this.kind = PlaceKind.city,
    this.hintText,
    this.helperText,
    this.errorText,
    this.icon,
    this.required = false,
    this.optional = false,
    this.near,
    this.onSelected,
    this.onChanged,
  });

  @override
  State<LocationSearchField> createState() => _LocationSearchFieldState();
}

class _LocationSearchFieldState extends State<LocationSearchField> {
  final _focus = FocusNode();
  Timer? _debounce;
  List<LocationSuggestion> _results = const [];
  bool _loading = false;
  bool _searched = false;
  bool _failed = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) {
        // Let a tap on a suggestion land before the list closes.
        Future.delayed(const Duration(milliseconds: 200), () {
          if (mounted && !_focus.hasFocus) setState(() => _clearResults());
        });
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _clearResults() {
    _results = const [];
    _searched = false;
    _failed = false;
    _loading = false;
  }

  void _onChanged(String value) {
    widget.onChanged?.call(value);
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(_clearResults);
      return;
    }
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final id = ++_requestId;
      final res = await LocationService.searchPlaces(value, kind: widget.kind, near: widget.near?.call());
      if (!mounted || id != _requestId) return;
      setState(() {
        _results = res;
        _failed = res.isEmpty && LocationService.lastSearchFailed;
        _loading = false;
        _searched = true;
      });
    });
  }

  void _pick(LocationSuggestion s) {
    _debounce?.cancel();
    _requestId++;
    final text = widget.kind.titleOf(s);
    widget.controller.text = text;
    widget.controller.selection = TextSelection.collapsed(offset: text.length);
    setState(_clearResults);
    _focus.unfocus();
    widget.onSelected?.call(s);
    widget.onChanged?.call(text);
  }

  IconData get _defaultIcon {
    switch (widget.kind) {
      case PlaceKind.city:
        return Icons.location_city_rounded;
      case PlaceKind.state:
        return Icons.map_outlined;
      case PlaceKind.country:
        return Icons.public_rounded;
      case PlaceKind.area:
        return Icons.place_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasError = (widget.errorText ?? '').isNotEmpty;
    final showList = _focus.hasFocus && (_results.isNotEmpty || (_searched && !_loading));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label.isNotEmpty)
          AppFieldLabel(widget.label, required: widget.required, optional: widget.optional, hasError: hasError),
        TextField(
          controller: widget.controller,
          focusNode: _focus,
          onChanged: _onChanged,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(fontSize: 14.5, color: AppColors.textPrimary),
          decoration: AppFormStyle.decoration(
            hint: widget.hintText,
            icon: widget.icon ?? _defaultIcon,
            hasError: hasError,
            suffix: _loading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : const Icon(Icons.search_rounded, size: 20, color: AppFormStyle.hint),
          ),
        ),
        if (showList)
          Container(
            margin: const EdgeInsets.only(top: 4),
            constraints: const BoxConstraints(maxHeight: 240),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppFormStyle.border),
              boxShadow: const [BoxShadow(color: Color(0x1A0F172A), blurRadius: 12, offset: Offset(0, 6))],
            ),
            child: _results.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(_failed ? Icons.wifi_off_rounded : Icons.info_outline_rounded,
                            size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                              _failed
                                  ? 'Could not search places right now. You can keep what you typed.'.tr
                                  : 'No match found. You can keep what you typed.'.tr,
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: _results.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                    itemBuilder: (_, i) {
                      final s = _results[i];
                      final sub = widget.kind.subtitleOf(s);
                      return InkWell(
                        onTap: () => _pick(s),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Row(
                            children: [
                              Icon(_defaultIcon, size: 18, color: AppColors.primaryBlue),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(widget.kind.titleOf(s),
                                        style: const TextStyle(
                                            fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                                    if (sub.isNotEmpty)
                                      Text(sub,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        AppFieldFooter(helperText: widget.helperText, errorText: widget.errorText),
      ],
    );
  }
}
