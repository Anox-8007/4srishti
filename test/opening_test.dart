import 'dart:async';
import 'dart:io';
import 'dart:ui' show instantiateImageCodec;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:srishti_papers/app_version.dart';
import 'package:srishti_papers/screens/opening_screen.dart';
import 'package:srishti_papers/screens/settings_screen.dart';

void main() {
  Future<void> open(WidgetTester tester, Future<void> ready, {bool still = false}) => tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: OpeningScreen(ready: ready, child: const Text('App')),
        ),
      ));

  testWidgets('the animation is a 3 second picture that plays once', (tester) async {
    await tester.runAsync(() async {
      final bytes = await File('assets/animations/opening.webp').readAsBytes();
      final codec = await instantiateImageCodec(bytes);
      var total = Duration.zero;
      for (var i = 0; i < codec.frameCount; i++) {
        final frame = await codec.getNextFrame();
        total += frame.duration;
        frame.image.dispose();
      }
      expect(total.inMilliseconds, closeTo(OpeningScreen.length.inMilliseconds, 50));
      // Counts repeats after the first play.
      expect(codec.repetitionCount, 0);
    });
  });

  testWidgets('the app opens after 3 seconds', (tester) async {
    await open(tester, Future.value());
    await tester.pump(const Duration(milliseconds: 2900));
    expect(find.text('App'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('App'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('the app waits for the saved data', (tester) async {
    final ready = Completer<void>();
    await open(tester, ready.future);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('App'), findsNothing);
    ready.complete();
    await tester.pumpAndSettle();
    expect(find.text('App'), findsOneWidget);
  });

  testWidgets('no wait when the device removes animations', (tester) async {
    await open(tester, Future.value(), still: true);
    await tester.pumpAndSettle();
    expect(find.text('App'), findsOneWidget);
  });

  testWidgets('Settings shows the version', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.scrollUntilVisible(find.text(versionLabel), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text(versionLabel), findsOneWidget);
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: $appVersion+'));
  });
}
