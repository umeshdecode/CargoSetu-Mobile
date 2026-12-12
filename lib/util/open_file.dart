import 'dart:io';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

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
      return 'No app on this phone can open PDFs. Install a PDF viewer. The file is saved at $savedPath';
    case OpenFileResult.failed:
      return 'Could not open the PDF. It is saved at $savedPath';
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
