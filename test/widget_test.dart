import 'package:flutter_test/flutter_test.dart';
import 'package:srishti_papers/gemini.dart';
import 'package:srishti_papers/models.dart';
import 'package:srishti_papers/pdf/paper_html.dart';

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
