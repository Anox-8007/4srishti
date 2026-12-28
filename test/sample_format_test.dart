import 'package:flutter_test/flutter_test.dart';
import 'package:srishti_papers/gemini.dart';
import 'package:srishti_papers/models.dart';
import 'package:srishti_papers/numbering.dart';
import 'package:srishti_papers/pdf/paper_html.dart';

void main() {
  test('formatNumber follows the sample\'s own numbering style', () {
    expect(formatNumber('1.', 3), '3.');
    expect(formatNumber('Q1', 12), 'Q12');
    expect(formatNumber('i)', 4), 'iv)');
    expect(formatNumber('(I)', 9), '(IX)');
    expect(formatNumber('(a)', 3), '(c)');
    expect(formatNumber('A.', 2), 'B.');
    expect(formatNumber('१)', 12), '१२)');
    expect(formatNumber('क)', 3), 'ग)');
    expect(formatNumber('(क)', 5), '(ङ)');
    expect(formatNumber('', 2), '2.');
    expect(formatNumber('Question', 2), '2.');
  });

  test('section numbering, parts and passages survive saving', () {
    final t = StyleTemplate.fromJson({
      'id': 't1',
      'name': 'Hindi revision',
      'subject': 'Hindi',
      'numbering': '1.',
      'sections': [
        {'heading': 'I. शब्दार्थ', 'type': 'one_word', 'count': 5, 'marksEach': 0, 'numbering': 'i)'},
        {
          'part': 'अपठित गद्यांश',
          'heading': 'गद्यांश पढ़कर उत्तर लिखिए',
          'type': 'passage',
          'count': 3,
          'marksEach': 1,
          'numbering': 'क)'
        },
      ],
    });
    final again = StyleTemplate.fromJson(t.toJson());
    expect(again.sections[0].numbering, 'i)');
    expect(again.sections[0].part, '');
    expect(again.sections[1].part, 'अपठित गद्यांश');
    expect(again.sections[1].type, 'passage');

    final old = TemplateSection.fromJson({'heading': 'A', 'type': 'mcq', 'count': 2, 'marksEach': 1});
    expect(old.numbering, '');
    expect(old.part, '');
  });

  PaperSection passageSection({String passage = 'एक तितली बाग में थी।'}) => PaperSection(
        heading: 'गद्यांश पढ़कर उत्तर लिखिए',
        type: 'passage',
        marksEach: 1,
        count: 2,
        numbering: 'क)',
        part: 'अपठित गद्यांश',
        passage: passage,
        questions: [
          Question(text: 'तितली कहाँ थी?', answer: 'बाग में'),
          Question(text: 'तितली के पंख कैसे थे?', answer: 'कोमल'),
        ],
      );

  test('checkFormat asks for a passage in passage sections', () {
    final t = StyleTemplate(id: 't', name: 'n', subject: 'Hindi', sections: [
      TemplateSection(heading: 'h', type: 'passage', count: 2, marksEach: 1),
    ]);
    expect(checkFormat([passageSection()], t), isNull);
    expect(checkFormat([passageSection(passage: '')], t), contains('passage'));
  });

  test('printed paper uses each section\'s own numbering', () {
    final p = Paper(
      id: 'p',
      code: 'HIN-001',
      subject: 'Hindi',
      numbering: '1.',
      sections: [
        PaperSection(
          heading: 'I. शब्दार्थ',
          type: 'one_word',
          marksEach: 0,
          count: 2,
          numbering: 'i)',
          questions: [Question(text: 'बगीचा', answer: 'बाग'), Question(text: 'लाभ', answer: 'फायदा')],
        ),
        PaperSection(
          heading: 'Plain section',
          type: 'short',
          marksEach: 2,
          count: 1,
          questions: [Question(text: 'Why?', answer: 'Because')],
        ),
        passageSection(),
      ],
    );
    final html = questionPaperHtml(p);
    expect(html, contains('>i)<'));
    expect(html, contains('>ii)<'));
    expect(html, contains('>1.<')); // sections without their own numbering use the paper's
    expect(html, contains('>क)<'));
    expect(html, contains('>ख)<'));
    expect(html, contains('class="part">अपठित गद्यांश'));
    expect(html, contains('class="passage">एक तितली बाग में थी।'));
    expect(html, isNot(contains('[0]')));

    final key = answerKeyHtml(p);
    expect(key, contains('>ख)<'));
    expect(key, contains('बाग में'));
  });
}
