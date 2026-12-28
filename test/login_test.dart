import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:srishti_papers/pdf/paper_html.dart';
import 'package:srishti_papers/models.dart';
import 'package:srishti_papers/screens/login_screen.dart';
import 'package:srishti_papers/screens/settings_screen.dart';
import 'package:srishti_papers/theme.dart';

void main() {
  testWidgets('the login page shows both ways in, and going on without opens the app', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const LoginGate(child: Text('App'))));
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.text('App'), findsNothing);
    await tester.ensureVisible(find.text('Continue without signing in'));
    await tester.tap(find.text('Continue without signing in'));
    await tester.pumpAndSettle();
    expect(find.text('App'), findsOneWidget);
  });

  testWidgets('the login page fits a small phone with big text', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(320, 480), textScaler: TextScaler.linear(1.6)),
        child: LoginScreen(busy: false, onSignIn: () {}, onSkip: () {}),
      ),
    ));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings offers the sign-in', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    expect(find.text('Google account'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);
  });

  test('the PDF page runs no code from other websites', () {
    final html = questionPaperHtml(Paper(id: 'p', code: 'MAT-0001', subject: 'Maths'), forPdf: true);
    final scripts = RegExp(r'<script[^>]*src="([^"]*)"').allMatches(html).map((m) => m[1]);
    expect(scripts, ['html2pdf.bundle.min.js']);
  });
}
