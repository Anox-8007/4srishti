import 'package:flutter/foundation.dart';

/// The bottom-bar tabs, in order.
enum AppTab { home, subjects, make, play, papers }

/// The open tab. Screens set it to jump between tabs, for example
/// "Make a Science paper" on a subject page opens Make.
final appTab = ValueNotifier<AppTab>(AppTab.home);

/// The subject the Make tab should start on, set before switching to it.
final makeSubject = ValueNotifier<String?>(null);

void openMakeFor(String subject) {
  makeSubject.value = subject;
  appTab.value = AppTab.make;
}
