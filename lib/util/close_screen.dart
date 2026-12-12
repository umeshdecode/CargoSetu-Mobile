import 'package:get/get.dart';

/// Closes the current screen and hands [result] back to whoever opened it.
///
/// Use this instead of `Get.back(result: ...)` after a save. In GetX 4, `Get.back()` first
/// checks for an open snackbar and, if there is one, closes only the snackbar and returns
/// without popping the screen. So "show 'Saved' then Get.back()" (or a Get.back() while an
/// earlier warning is still on screen) left the user on the form with nothing visible
/// happening, and tapping Save again created a second record.
///
/// Snackbars live in the root overlay, so popping the route leaves them showing.
void closeScreen<T>([T? result]) {
  final navigator = Get.key.currentState;
  if (navigator != null && navigator.canPop()) {
    navigator.pop<T>(result);
  }
}

