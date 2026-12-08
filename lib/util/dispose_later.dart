import 'package:flutter/widgets.dart';

/// Runs [dispose] once the screen can no longer use the objects it frees.
///
/// GetX calls `onClose` (and list rows are removed) while the old widgets can still
/// rebuild once more, for example during the route's exit animation or when the keyboard
/// closes. Disposing a TextEditingController right away then throws "A
/// TextEditingController was used after being disposed". Waiting for the frame and the
/// page transition to finish avoids that.
void disposeLater(VoidCallback dispose) {
  Future<void>.delayed(const Duration(milliseconds: 800), () {
    try {
      dispose();
    } catch (_) {
      // Already disposed elsewhere; nothing left to free.
    }
  });
}
