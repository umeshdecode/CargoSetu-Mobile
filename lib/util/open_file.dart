import 'dart:io';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:get/get.dart' show Trans;

/// What happened when the app tried to open a saved file.
enum OpenFileResult { opened, noApp, failed }

const _channel = MethodChannel('cargosetu/files');

/// Opens a saved PDF (or other file) in a viewer app.
///
/// Android 7+ refuses `file://` URIs (url_launcher only showed an empty chooser and then
/// failed), so on Android MainActivity copies the file into the app's cache folder and
/// hands it over through the app's FileProvider as a `content://` URI. Other platforms
/// use url_launcher.
Future<OpenFileResult> openSavedFile(String path, {String mime = 'application/pdf'}) async {
  try {
    if (Platform.isAndroid) {
      final answer = await _channel.invokeMethod<String>('openFile', {'path': path, 'mime': mime});
      return answer == 'no_app' ? OpenFileResult.noApp : OpenFileResult.opened;
    }
    final ok = await launchUrl(Uri.file(path), mode: LaunchMode.externalApplication);
    return ok ? OpenFileResult.opened : OpenFileResult.failed;
  } catch (_) {
    return OpenFileResult.failed;
  }
}

/// The message to show when [result] is not [OpenFileResult.opened].
String openFileProblem(OpenFileResult result, String savedPath) {
  switch (result) {
    case OpenFileResult.noApp:
      return 'No app on this phone can open PDFs. Install a PDF viewer. The file is saved at @savedPath'.trParams({'savedPath': '$savedPath'});
    case OpenFileResult.failed:
      return 'Could not open the PDF. It is saved at @savedPath'.trParams({'savedPath': '$savedPath'});
    case OpenFileResult.opened:
      return '';
  }
}

/// Saves [bytes] as [fileName] in the phone's public Downloads folder, where the file
/// manager and other apps can find it.
///
/// On Android 10+ this goes through MediaStore (no storage permission needed); older
/// Android saves into the app's own Download folder. Answers where the file went, e.g.
/// "Downloads/Quotation_ACV-001.pdf", or null when the phone refused (the caller can then
/// fall back to [TemplateService.savePdfToFile]).
Future<String?> saveToDownloads(List<int> bytes, String fileName, {String mime = 'application/pdf'}) async {
  if (!Platform.isAndroid) return null;
  try {
    return await _channel.invokeMethod<String>('saveToDownloads', {
      'bytes': bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
      'name': fileName,
      'mime': mime,
    });
  } catch (_) {
    return null;
  }
}

/// How [shareFileToWhatsApp] went.
enum ShareFileResult { whatsApp, chooser, failed }

/// Sends the saved file at [path] with [text] as its caption to WhatsApp (or WhatsApp
/// Business), straight into the chat with [phone] when given (digits with country code,
/// e.g. 919876543210). A wa.me link can only carry text, so on Android this goes through
/// MainActivity, which shares the file as a content:// URI. Without WhatsApp, the phone's
/// share sheet opens instead.
Future<ShareFileResult> shareFileToWhatsApp(String path,
    {required String text, String? phone, String mime = 'application/pdf'}) async {
  if (!Platform.isAndroid) return ShareFileResult.failed;
  try {
    final answer = await _channel.invokeMethod<String>('shareFile', {
      'path': path,
      'mime': mime,
      'text': text,
      'phone': phone,
      'packages': const ['com.whatsapp', 'com.whatsapp.w4b'],
    });
    return answer == 'chooser' ? ShareFileResult.chooser : ShareFileResult.whatsApp;
  } catch (_) {
    return ShareFileResult.failed;
  }
}

/// WhatsApp number for [mobile]: digits only, with India's 91 added to a bare 10-digit number.
String whatsAppNumber(String? mobile) {
  final digits = (mobile ?? '').replaceAll(RegExp(r'[^\d]'), '');
  return digits.length == 10 ? '91$digits' : digits;
}
