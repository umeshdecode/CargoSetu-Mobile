import 'dart:io';

import 'package:cargo_setu/company/image_editing/company_image_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory dir;
  late File photo;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('editor_test_');
    final image = img.Image(width: 240, height: 120);
    img.fill(image, color: img.ColorRgb8(236, 230, 214));
    img.drawLine(image,
        x1: 30, y1: 80, x2: 210, y2: 40, color: img.ColorRgb8(30, 50, 150), thickness: 5);
    photo = File('${dir.path}/signature.png')
      ..writeAsBytesSync(img.encodePng(image));
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> openEditor(WidgetTester tester, CompanyImageKind kind) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: CompanyImageEditorScreen(source: photo, kind: kind),
      ));
      // Reading and decoding the photo happens off the test clock.
      for (var i = 0; i < 40 && find.byType(RawImage).evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
  }

  testWidgets('signature editor shows framing tools and a Next step',
      (tester) async {
    await openEditor(tester, CompanyImageKind.signature);

    expect(find.byType(RawImage), findsOneWidget);
    expect(find.text('Adjust signature'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Wide 3:1'), findsOneWidget);
    expect(find.byTooltip('Move left'), findsOneWidget);
    expect(find.text('Straighten'), findsOneWidget);

    await tester.tap(find.byTooltip('Turn right'));
    await tester.pump();
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pump();
    await tester.tap(find.byTooltip('Move left'));
    await tester.pump();
    await tester.tap(find.text('Wide 3:1'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('logo editor saves in one step', (tester) async {
    await openEditor(tester, CompanyImageKind.logo);

    expect(find.text('Adjust logo'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Square'), findsOneWidget);
  });
}
