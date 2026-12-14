import 'package:cargo_setu/business_card/controllers/card_config_controller.dart';
import 'package:cargo_setu/business_card/screens/card_customize_screen.dart';
import 'package:cargo_setu/business_card/widgets/card_capture_mixin.dart';
import 'package:cargo_setu/business_card/widgets/dynamic_business_card.dart';
import 'package:cargo_setu/lr/widgets/lr_widgets.dart' show safeFileName;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// A staff member's own personal digital business card — their name,
/// designation, photo and contact details — separate from the company's
/// shared card, with its own customization.
class MyBusinessCardScreen extends StatefulWidget {
  const MyBusinessCardScreen({super.key});

  @override
  State<MyBusinessCardScreen> createState() => _MyBusinessCardScreenState();
}

class _MyBusinessCardScreenState extends State<MyBusinessCardScreen> with CardCaptureMixin {
  late final CardConfigController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.put(CardConfigController(CardOwnerType.staff), tag: 'my-card');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Business Card')),
      body: Obx(() {
        final card = _controller.card.value;
        if (_controller.isLoading.value && card == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (card == null) {
          return const Center(child: Text('Could not load your card'));
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RepaintBoundary(
                key: cardKey,
                child: DynamicBusinessCard(config: card),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await Get.to(() => const CardCustomizeScreen(ownerType: CardOwnerType.staff));
                    _controller.load();
                  },
                  icon: const Icon(Icons.palette_outlined, size: 16),
                  label: const Text('Customize'),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: OutlinedButton.icon(
                        onPressed: downloading
                            ? null
                            : () => downloadCard('BusinessCard_${safeFileName(card.name)}.png'),
                        icon: downloading
                            ? const SizedBox(
                                width: 16, height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.download_outlined, size: 16),
                        label: const Text('Download'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: OutlinedButton.icon(
                        onPressed: sharing
                            ? null
                            : () => shareCard(
                                  'BusinessCard_${safeFileName(card.name)}.png',
                                  shareText: 'Here is my business card',
                                ),
                        icon: sharing
                            ? const SizedBox(
                                width: 16, height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.share_outlined, size: 16),
                        label: const Text('Share'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }),
    );
  }
}
