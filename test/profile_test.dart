import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:srishti_papers/avatar.dart';
import 'package:srishti_papers/main.dart';
import 'package:srishti_papers/models.dart';
import 'package:srishti_papers/pdf/paper_html.dart';
import 'package:srishti_papers/profile.dart';
import 'package:srishti_papers/screens/settings_screen.dart';
import 'package:srishti_papers/screens/setup_screen.dart';
import 'package:srishti_papers/storage.dart';
import 'package:srishti_papers/theme.dart';

void main() {
  Future<void> show(WidgetTester tester, {Size size = const Size(390, 844), double text = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(const SrishtiApp(home: SetupGate(child: HomeShell())));
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.clearAll();
  });

  testWidgets('a new family answers three short screens', (tester) async {
    await show(tester);
    expect(find.text('Who is learning?'), findsOneWidget);
    await tester.tap(find.text('Next')); // nothing typed yet
    await tester.pumpAndSettle();
    expect(find.text('Who is learning?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' Asha ');
    await tester.pump();
    await tap(tester, find.bySemanticsLabel('Panda'));
    await tap(tester, find.text('Next'));

    await tap(tester, find.text('Grade 2'));
    await tap(tester, find.text('Other'));
    await tester.enterText(find.widgetWithText(TextField, 'Name of the board'), 'Kerala');
    await tester.enterText(find.widgetWithText(TextField, 'School'), 'Lakeside School');
    await tester.pump();
    await tap(tester, find.text('Next'));

    await tap(tester, find.text('English'));
    await tap(tester, find.text('Tamil'));
    await tester.enterText(find.byType(TextField), 'Drawing');
    await tap(tester, find.text('Add'));
    await tap(tester, find.text('Start'));

    expect(find.text('Hi, Asha!'), findsOneWidget);
    expect(find.byType(ChildAvatar), findsOneWidget);
    expect(store.profile.avatar, 'panda');
    expect(store.profile.school, 'Lakeside School');
    expect(store.gradeTag, 'Grade 2 – Kerala');
    expect(store.subjects, ['English', 'Tamil', 'Drawing']);
  });

  testWidgets('an existing family is asked once and keeps everything', (tester) async {
    await store.updateSettings(gradeTag: 'Grade 4 - CBSE', subjects: ['Maths', 'Chess']);
    await store.saveChapter(Chapter(id: 'c1', subject: 'Maths', name: 'Fractions'));
    await show(tester);
    await tester.enterText(find.byType(TextField), 'Asha');
    await tester.pump();
    for (final button in ['Next', 'Next', 'Start']) {
      await tap(tester, find.text(button));
    }
    expect(store.gradeTag, 'Grade 4 - CBSE'); // chapters are filed under this exact text
    expect(store.subjects, ['Maths', 'Chess']);
    expect(store.chaptersFor('Maths').single.name, 'Fractions');

    final again = AppStore();
    await tester.runAsync(again.load); // reads a real file
    expect(again.profile.name, 'Asha');
    expect(again.profile.setupDone, isTrue);
  });

  testWidgets('a school year typed without a board can stay', (tester) async {
    await store.updateSettings(gradeTag: 'Class Five');
    await show(tester);
    await tester.enterText(find.byType(TextField), 'Asha');
    await tester.pump();
    for (final button in ['Next', 'Next', 'Start']) {
      await tap(tester, find.text(button));
    }
    expect(store.gradeTag, 'Class Five');
  });

  testWidgets('it can be skipped, and is not asked again', (tester) async {
    await show(tester);
    await tap(tester, find.text('Skip for now'));
    expect(find.text('Hi there!'), findsOneWidget);
    expect(store.profile.setupDone, isTrue);
    expect(store.subjects, defaultSubjects);
  });

  testWidgets('the screens fit a small phone with big text', (tester) async {
    await show(tester, size: const Size(320, 480), text: 1.6);
    await tester.enterText(find.byType(TextField), 'W' * maxNameLength);
    await tester.pump();
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('LKG'));
    await tap(tester, find.text('IB'));
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Maths'));
    await tap(tester, find.text('Start'));
    expect(find.textContaining('Hi, W'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every avatar draws, in Hindi and Malayalam too', (tester) async {
    for (final a in [letterAvatar, ...avatarCharacters]) {
      await tester.pumpWidget(MaterialApp(home: ChildAvatar(ChildProfile(name: 'Asha', avatar: a))));
      expect(tester.takeException(), isNull);
    }
    expect(const ChildProfile(name: 'आशा').letter, 'आ');
    expect(const ChildProfile(name: 'കൃഷ്ണ').letter, isNot('ക')); // the vowel sign stays with its letter
    expect(const ChildProfile(name: 'asha').letter, 'A');
  });

  testWidgets('Settings changes the details', (tester) async {
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await store.updateSettings(profile: const ChildProfile(name: 'Asha', school: 'Lakeside', setupDone: true));
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const SettingsScreen()));
    await tester.enterText(find.widgetWithText(TextField, 'First name'), 'Ravi');
    await tester.enterText(find.widgetWithText(TextField, 'School'), '');
    await tester.pump();
    await tap(tester, find.bySemanticsLabel('Blue'));
    await tap(tester, find.text('Save').first);
    expect(store.profile.name, 'Ravi');
    expect(store.profile.school, isEmpty);
    expect(store.profile.colour, 1);
  });

  test('restoring a backup from before this keeps the details', () async {
    await store.updateSettings(profile: const ChildProfile(name: 'Asha', setupDone: true));
    await store.importBackup(jsonEncode({'version': 1, 'chapters': []}));
    expect(store.profile.name, 'Asha');
  });

  group('the top of a paper', () {
    const year = 'Grade 4 – CBSE';
    Paper paper({String title = 'Unit test', String grade = year, List<String> fields = const ['Name', 'Roll no.', 'Date']}) =>
        Paper(id: 'p', code: 'MAT-0001', subject: 'Maths', title: title, gradeTag: grade, headerFields: fields);
    String html(Paper p, ChildProfile child) => questionPaperHtml(p, heading: PaperHeading.of(child, p, year));
    String lines(String h) => RegExp('<div class="lines">.*?</div>').firstMatch(h)?[0] ?? '';
    const asha = ChildProfile(name: 'Asha', school: 'Lakeside School', section: 'B');

    test('has the school, name and class, and leaves the other lines to write on', () {
      final h = html(paper(), asha);
      expect(h, contains('<div class="school">Lakeside School</div>'));
      expect(lines(h),
          '<div class="lines"><span>Name: <b>Asha</b></span><span>Class: <b>4 B</b></span><span>Roll no.:</span><span>Date:</span></div>');
    });

    test('is unchanged when nothing was filled in', () {
      expect(html(paper(), const ChildProfile(setupDone: true)), questionPaperHtml(paper()));
    });

    test('leaves out what is blank', () {
      final h = html(paper(), const ChildProfile(name: 'Asha'));
      expect(h, isNot(contains('class="school"')));
      expect(lines(h), contains('Class: <b>4</b>'));
      expect(lines(html(paper(), const ChildProfile(school: 'Lakeside'))), contains('<span>Name:</span>'));
    });

    test('uses the sample paper\'s own words', () {
      final h = lines(html(paper(fields: ['नाम :', 'कक्षा', 'पेर्', 'School name', "Teacher's name", 'Class & Section']), asha));
      expect(h, contains('नाम: <b>Asha</b>'));
      expect(h, contains('कक्षा: <b>4 B</b>'));
      expect(h, contains('Teacher\'s name:</span>'));
      expect(h, isNot(contains('School name')));
      expect(RegExp('>Name:').hasMatch(h), isFalse);
    });

    test('does not print the school twice, and last year\'s paper keeps its class', () {
      expect(html(paper(title: 'LAKESIDE SCHOOL, Term 1'), asha), isNot(contains('class="school"')));
      expect(lines(html(paper(grade: 'Grade 3 – CBSE'), asha)), contains('Class: <b>3</b>'));
    });

    test('is safe with symbols, and the answer key has none of it', () {
      expect(html(paper(), const ChildProfile(name: '<b>A&B')), contains('&lt;b&gt;A&amp;B'));
      expect(answerKeyHtml(paper()), isNot(contains('class="lines"')));
    });
  });
}
