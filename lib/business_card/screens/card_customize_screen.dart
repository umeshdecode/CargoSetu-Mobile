import 'package:cargo_setu/business_card/controllers/card_config_controller.dart';
import 'package:cargo_setu/business_card/model/card_config_model.dart';
import 'package:cargo_setu/business_card/widgets/dynamic_business_card.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// A curated accent-color palette — kept small and fixed rather than a
/// freeform color picker, since no such package is in pubspec.yaml yet.
const List<String> kCardAccentSwatches = [
  '#1E293B', // Navy (default)
  '#0F766E', // Teal
  '#7C3AED', // Violet
  '#B91C1C', // Red
  '#C2410C', // Orange
  '#0369A1', // Blue
  '#15803D', // Green
  '#334155', // Slate
];

/// Lets an admin (company card) or any staff member (their own card) pick an
/// accent color and which fields show, with a live preview, then saves it.
class CardCustomizeScreen extends StatefulWidget {
  const CardCustomizeScreen({super.key, required this.ownerType});

  final CardOwnerType ownerType;

  @override
  State<CardCustomizeScreen> createState() => _CardCustomizeScreenState();
}

class _CardCustomizeScreenState extends State<CardCustomizeScreen> {
  late final CardConfigController _controller;
  String? _template;
  String? _accentColor;
  Set<String>? _visibleFields;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(
      CardConfigController(widget.ownerType),
      tag: widget.ownerType.name,
    );
    ever(_controller.card, (card) {
      if (card != null && _accentColor == null) {
        setState(() {
          _template = card.template;
          _accentColor = card.accentColor;
          _visibleFields = Set<String>.from(card.visibleFields);
        });
      }
    });
  }

  Future<void> _save() async {
    if (_template == null || _accentColor == null || _visibleFields == null) return;
    final ok = await _controller.save(
      template: _template!,
      accentColor: _accentColor!,
      visibleFields: _visibleFields!,
    );
    if (ok) {
      AppSnackbar.success('Card updated');
      closeScreen(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Customize Card')),
      body: Obx(() {
        if (_controller.isLoading.value && _controller.card.value == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final card = _controller.card.value;
        if (card == null) {
          return const Center(child: Text('Could not load the card'));
        }
        final template = _template ?? card.template;
        final accent = _accentColor ?? card.accentColor;
        final visible = _visibleFields ?? card.visibleFields;
        final previewConfig = card.copyWith(template: template, accentColor: accent, visibleFields: visible);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DynamicBusinessCard(config: previewConfig),
              const SizedBox(height: 28),
              const Text('Layout', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              SizedBox(
                height: 104,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: kCardTemplates.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) {
                    final t = kCardTemplates[i];
                    final selected = t == template;
                    return GestureDetector(
                      onTap: () => setState(() => _template = t),
                      child: Column(
                        children: [
                          Container(
                            width: 110,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected ? Colors.black87 : Colors.black12,
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: IgnorePointer(
                              child: DynamicBusinessCard(config: previewConfig.copyWith(template: t)),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            cardTemplateLabel(t),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 28),
              const Text('Accent Color', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: kCardAccentSwatches.map((hex) {
                  final selected = hex == accent;
                  final color = Color(int.parse(hex.replaceFirst('#', '0xFF')));
                  return GestureDetector(
                    onTap: () => setState(() => _accentColor = hex),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: selected
                            ? Border.all(color: Colors.black87, width: 3)
                            : Border.all(color: Colors.black12),
                      ),
                      child: selected ? const Icon(Icons.check, color: Colors.white, size: 18) : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 28),
              const Text('Visible Fields', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              for (final field in kCardFieldOrder)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(_fieldLabel(field.$1)),
                  value: visible.contains(field.$1),
                  onChanged: (checked) {
                    final updated = Set<String>.from(visible);
                    if (checked == true) {
                      updated.add(field.$1);
                    } else {
                      updated.remove(field.$1);
                    }
                    setState(() => _visibleFields = updated);
                  },
                ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: Obx(() => ElevatedButton(
                      onPressed: _controller.isSaving.value ? null : _save,
                      child: _controller.isSaving.value
                          ? const SizedBox(
                              width: 18, height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Save'),
                    )),
              ),
            ],
          ),
        );
      }),
    );
  }

  String _fieldLabel(String code) {
    switch (code) {
      case 'EMAIL':
        return 'Email';
      case 'PHONE':
        return 'Phone';
      case 'CITY':
        return 'City';
      case 'WEBSITE':
        return 'Website';
      default:
        return code;
    }
  }
}
