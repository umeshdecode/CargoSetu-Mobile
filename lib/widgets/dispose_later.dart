import 'package:flutter/foundation.dart';

/// Disposes a controller made for a dialog once the dialog's closing animation is over.
///
/// `final c = TextEditingController(); await showDialog(...); c.dispose();` disposes it while the
/// dialog is still animating out and its TextField still listens, which throws
/// "A TextEditingController was used after being disposed" and then "_dependents.isEmpty".
void disposeLater(ChangeNotifier controller, {Duration after = const Duration(seconds: 1)}) {
  Future<void>.delayed(after, controller.dispose);
}
