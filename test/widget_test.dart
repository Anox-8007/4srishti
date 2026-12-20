import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:srishti_papers/main.dart';
import 'package:srishti_papers/nav.dart';
import 'package:srishti_papers/subject_style.dart';
import 'package:srishti_papers/gemini.dart';
import 'package:srishti_papers/models.dart';
import 'package:srishti_papers/pdf/paper_html.dart';
import 'package:srishti_papers/pdf/prepared_pdf.dart';

StyleTemplate _template() => StyleTemplate(
      id: 't1',
      name: 'Unit test',
      subject: 'Maths',
      totalMarks: 8,
      sections: [
        TemplateSection(heading: 'Section A', type: 'mcq', count: 2, marksEach: 1),
        TemplateSection(heading: 'Section B', type: 'short', count: 3, marksEach: 3, answerAny: 2),
      ],
    );

Question _q({int options = 0}) => Question(
      text: 'What is 1/2 of 10?',
      options: List.generate(options, (i) => '$i'),
      answer: '5',
    );

void main() {
  testWidgets('home shows the make-a-paper banner and five tabs that switch', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SrishtiApp());
    expect(find.text('Make a practice paper'), findsOneWidget);
    for (final label in ['Home', 'Subjects', 'Make', 'Play', 'My papers']) {
      expect(find.text(label), findsWidgets);
    }
    await tester.tap(find.text('Play'));
    await tester.pumpAndSettle();
    expect(appTab.value, AppTab.play);
    expect(find.text("Let's play!"), findsOneWidget);
    appTab.value = AppTab.home;
  });

  testWidgets('subject chip shows its chapter count and review dot', (tester) async {
    final semantics = tester.ensureSemantics();
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SubjectChip(subject: 'Maths', selected: false, count: 3, needsReview: true, onTap: () => tapped = true),
      ),
    ));
    expect(find.bySemanticsLabel('Maths, 3 chapters, needs review'), findsOneWidget);
    await tester.tap(find.byType(SubjectChip));
    expect(tapped, isTrue);
    semantics.dispose();
  });

  test('PDF file names are safe and the PDF page carries the PDF tool', () {
    expect(pdfFileName('Bahrain History', 'BAH-0002', true), 'Bahrain-History-BAH-0002-answer-key.pdf');
    final p = Paper(id: 'p', code: 'MAT-0001', subject: 'Maths');
    expect(questionPaperHtml(p, forPdf: true), contains('html2pdf'));
    expect(questionPaperHtml(p), isNot(contains('html2pdf')));
  });

  test('subjects added later still get a steady style', () {
    expect(subjectStyle('Art').seed, subjectStyle('art').seed);
    expect(subjectStyle('Hindi').glyph, 'अ');
  });

  test('section totals count only the questions that must be answered', () {
    expect(_template().computedTotal, 2 * 1 + 2 * 3);
  });

  test('a paper that matches the format passes the check', () {
    final t = _template();
    final sections = [
      PaperSection(heading: 'A', type: 'mcq', marksEach: 1, count: 2, questions: [_q(options: 4), _q(options: 4)]),
      PaperSection(heading: 'B', type: 'short', marksEach: 3, count: 3, questions: [_q(), _q(), _q()]),
    ];
    expect(checkFormat(sections, t), isNull);
  });

  test('a wrong question count is caught', () {
    final t = _template();
    final sections = [
      PaperSection(heading: 'A', type: 'mcq', marksEach: 1, count: 2, questions: [_q(options: 4)]),
      PaperSection(heading: 'B', type: 'short', marksEach: 3, count: 3, questions: [_q(), _q(), _q()]),
    ];
    expect(checkFormat(sections, t), contains('needs exactly 2'));
  });

  test('maths fractions are stacked and dates are left alone', () {
    final p = Paper(id: 'p', code: 'MAT-0001', subject: 'Maths', sections: [
      PaperSection(heading: 'A', type: 'short', marksEach: 1, count: 1, questions: [
        Question(text: 'Find 3/4 of 20 by 15/08/1947', answer: '15'),
      ]),
    ]);
    final html = questionPaperHtml(p);
    expect(html, contains('<span class="fr"><span>3</span><span>4</span></span>'));
    expect(html, contains('15/08/1947'));
  });
}
