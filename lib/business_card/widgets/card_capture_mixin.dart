import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cargo_setu/util/open_file.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';

/// Capture-to-PNG, download and share behaviour for a card widget wrapped in
/// a [RepaintBoundary] — shared by the company card and the personal staff
/// card so both download/share the same way instead of duplicating it.
mixin CardCaptureMixin<T extends StatefulWidget> on State<T> {
  final GlobalKey cardKey = GlobalKey();
  bool downloading = false;
  bool sharing = false;

  String get cardCacheDir => '${Directory.systemTemp.path}/business_cards';

  /// Renders the widget at [cardKey] to PNG bytes. Throws when it isn't on screen yet.
  Future<Uint8List> captureCardPng() async {
    final boundary = cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) throw StateError('Card is not ready yet'.tr);
    final image = await boundary.toImage(pixelRatio: 3.0);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not read the card image'.tr);
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> downloadCard(String fileName) async {
    if (downloading) return;
    setState(() => downloading = true);
    try {
      final bytes = await captureCardPng();
      final saved = await saveToDownloads(bytes, fileName, mime: 'image/png');
      if (saved == null) {
        AppSnackbar.error('Could not save the business card on this phone.'.tr);
        return;
      }
      AppSnackbar.success('Saved to @path'.trParams({'path': saved}));
    } catch (e) {
      AppSnackbar.error('Could not create the business card.'.tr);
    } finally {
      if (mounted) setState(() => downloading = false);
    }
  }

  Future<void> shareCard(String fileName, {required String shareText}) async {
    if (sharing) return;
    setState(() => sharing = true);
    try {
      final bytes = await captureCardPng();
      final dir = Directory(cardCacheDir);
      if (!await dir.exists()) await dir.create(recursive: true);
      final path = '${dir.path}/$fileName';
      await File(path).writeAsBytes(bytes, flush: true);

      final shared = await shareFileToWhatsApp(path, text: shareText, mime: 'image/png');
      if (shared == ShareFileResult.failed) {
        AppSnackbar.error('Could not share the business card.'.tr);
      }
    } catch (e) {
      AppSnackbar.error('Could not create the business card.'.tr);
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }
}
