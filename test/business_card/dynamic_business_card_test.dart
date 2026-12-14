import 'package:cargo_setu/business_card/model/card_config_model.dart';
import 'package:cargo_setu/business_card/widgets/dynamic_business_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every card layout must fit with long text and all fields on, at the tiny
/// template-picker size, the full preview size, and with large system fonts.
void main() {
  const config = CardConfigModel(
    accentColor: '#0F766E',
    visibleFields: {'PHONE', 'EMAIL', 'CITY', 'WEBSITE'},
    name: 'Shree Ganesh International Packers and Movers Private Limited',
    subtitle: 'Household Shifting, Car Carrier and Warehousing Services',
    email: 'customer.support.department@shreeganeshpackers.example.com',
    phone: '919876543210',
    city: 'Visakhapatnam',
    state: 'Andhra Pradesh',
    website: 'www.shreeganeshinternationalpackersmovers.example.com',
  );

  final variants = {
    'all fields': config,
    'two fields': config.copyWith(visibleFields: {'PHONE', 'EMAIL'}),
  };

  for (final template in kCardTemplates) {
    for (final variant in variants.entries) {
      for (final width in [64.0, 104.0, 360.0, 600.0]) {
        for (final scale in [1.0, 2.0]) {
          testWidgets('$template, ${variant.key}, fits at width $width, text scale $scale', (tester) async {
            await tester.pumpWidget(
              MaterialApp(
                home: MediaQuery(
                  data: MediaQueryData(size: const Size(800, 800), textScaler: TextScaler.linear(scale)),
                  child: Scaffold(
                    body: Align(
                      alignment: Alignment.topLeft,
                      child: SizedBox(
                        width: width,
                        child: DynamicBusinessCard(config: variant.value.copyWith(template: template)),
                      ),
                    ),
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull);
            expect(tester.getSize(find.byType(DynamicBusinessCard)).width, width);
          });
        }
      }
    }
  }
}
