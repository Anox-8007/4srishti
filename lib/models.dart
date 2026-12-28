/// Data models. Everything is stored as JSON on the device.
library;

enum Status { none, easy, review }

Status statusFromName(String? s) =>
    Status.values.firstWhere((e) => e.name == s, orElse: () => Status.none);

const defaultSubjects = <String>[
  'English',
  'Science',
  'Hindi',
  'Social Studies',
  'Bahrain History',
  'Maths',
  'Malayalam',
  'AHPL',
  'GK',
];

List<String> strList(dynamic v) =>
    v is List ? v.map((e) => '$e').where((e) => e.isNotEmpty).toList() : <String>[];

int toInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('${v ?? ''}'.trim()) ?? fallback;
}

String toStr(dynamic v) => v == null ? '' : '$v';

DateTime toDate(dynamic v) => DateTime.tryParse(toStr(v)) ?? DateTime.now();

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch}${(DateTime.now().millisecond * 7919) % 1000}';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// A textbook chapter read from uploaded pages.
class Chapter {
  final String id;
  String subject;
  String name;
  String topic;
  String language;
  String text;
  String gradeTag;
  int pages;
  List<String> concepts;
  Status status;
  DateTime createdAt;
  DateTime updatedAt;

  Chapter({
    required this.id,
    required this.subject,
    required this.name,
    this.topic = '',
    this.language = 'English',
    this.text = '',
    this.gradeTag = '',
    this.pages = 0,
    List<String>? concepts,
    this.status = Status.none,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : concepts = concepts ?? <String>[],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject': subject,
        'name': name,
        'topic': topic,
        'language': language,
        'text': text,
        'gradeTag': gradeTag,
        'pages': pages,
        'concepts': concepts,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Chapter.fromJson(Map<String, dynamic> j) => Chapter(
        id: toStr(j['id']),
        subject: toStr(j['subject']),
        name: toStr(j['name']),
        topic: toStr(j['topic']),
        language: toStr(j['language']).isEmpty ? 'English' : toStr(j['language']),
        text: toStr(j['text']),
        gradeTag: toStr(j['gradeTag']),
        pages: toInt(j['pages']),
        concepts: strList(j['concepts']),
        status: statusFromName(j['status'] as String?),
        createdAt: toDate(j['createdAt']),
        updatedAt: toDate(j['updatedAt']),
      );
}

/// One section of a sample paper's format.
class TemplateSection {
  String heading;
  String type; // mcq, fill_blanks, true_false, match, short, long, picture, passage, other
  int count;
  int marksEach;
  int? answerAny; // "Answer any N" — null when every question must be answered
  int optionsCount; // for MCQs
  String style; // how the questions look in the sample
  String example; // one example question from the sample
  String numbering; // how this section numbers its questions, e.g. "i)" or "क)"; empty = the paper's numbering
  String part; // the heading of a new part (e.g. "अपठित गद्यांश") that starts at this section, or empty

  TemplateSection({
    required this.heading,
    required this.type,
    required this.count,
    required this.marksEach,
    this.answerAny,
    this.optionsCount = 4,
    this.style = '',
    this.example = '',
    this.numbering = '',
    this.part = '',
  });

  /// Questions that count towards the total.
  int get countedQuestions =>
      (answerAny != null && answerAny! > 0 && answerAny! < count) ? answerAny! : count;

  int get sectionMarks => countedQuestions * marksEach;

  Map<String, dynamic> toJson() => {
        'heading': heading,
        'type': type,
        'count': count,
        'marksEach': marksEach,
        'answerAny': answerAny,
        'optionsCount': optionsCount,
        'style': style,
        'example': example,
        'numbering': numbering,
        'part': part,
      };

  factory TemplateSection.fromJson(Map<String, dynamic> j) {
    final any = toInt(j['answerAny'], 0);
    return TemplateSection(
      heading: toStr(j['heading']),
      type: toStr(j['type']).isEmpty ? 'other' : toStr(j['type']),
      count: toInt(j['count'], 1).clamp(1, 100),
      marksEach: toInt(j['marksEach'], 1).clamp(0, 100),
      answerAny: any > 0 ? any : null,
      optionsCount: toInt(j['optionsCount'], 4).clamp(2, 6),
      style: toStr(j['style']),
      example: toStr(j['example']),
      numbering: toStr(j['numbering']).trim(),
      part: toStr(j['part']).trim(),
    );
  }
}

/// The format of an uploaded sample paper. Generated papers copy it exactly.
class StyleTemplate {
  final String id;
  String name;
  String subject;
  String gradeTag;
  String title;
  String subtitle;
  List<String> headerFields;
  String timeAllowed;
  int totalMarks;
  List<String> instructions;
  String numbering;
  List<TemplateSection> sections;
  DateTime createdAt;

  StyleTemplate({
    required this.id,
    required this.name,
    required this.subject,
    this.gradeTag = '',
    this.title = '',
    this.subtitle = '',
    List<String>? headerFields,
    this.timeAllowed = '',
    this.totalMarks = 0,
    List<String>? instructions,
    this.numbering = '1.',
    List<TemplateSection>? sections,
    DateTime? createdAt,
  })  : headerFields = headerFields ?? <String>['Name', 'Roll no.', 'Date'],
        instructions = instructions ?? <String>[],
        sections = sections ?? <TemplateSection>[],
        createdAt = createdAt ?? DateTime.now();

  int get computedTotal => sections.fold(0, (a, s) => a + s.sectionMarks);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subject': subject,
        'gradeTag': gradeTag,
        'title': title,
        'subtitle': subtitle,
        'headerFields': headerFields,
        'timeAllowed': timeAllowed,
        'totalMarks': totalMarks,
        'instructions': instructions,
        'numbering': numbering,
        'sections': sections.map((s) => s.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory StyleTemplate.fromJson(Map<String, dynamic> j) => StyleTemplate(
        id: toStr(j['id']),
        name: toStr(j['name']),
        subject: toStr(j['subject']),
        gradeTag: toStr(j['gradeTag']),
        title: toStr(j['title']),
        subtitle: toStr(j['subtitle']),
        headerFields: j['headerFields'] is List ? strList(j['headerFields']) : null,
        timeAllowed: toStr(j['timeAllowed']),
        totalMarks: toInt(j['totalMarks']),
        instructions: strList(j['instructions']),
        numbering: toStr(j['numbering']).isEmpty ? '1.' : toStr(j['numbering']),
        sections: (j['sections'] as List? ?? [])
            .whereType<Map>()
            .map((s) => TemplateSection.fromJson(Map<String, dynamic>.from(s)))
            .toList(),
        createdAt: toDate(j['createdAt']),
      );
}

class Question {
  String text;
  List<String> options;
  List<String> left;
  List<String> right;
  String answer;
  String working;
  String marking;

  Question({
    required this.text,
    List<String>? options,
    List<String>? left,
    List<String>? right,
    this.answer = '',
    this.working = '',
    this.marking = '',
  })  : options = options ?? <String>[],
        left = left ?? <String>[],
        right = right ?? <String>[];

  Map<String, dynamic> toJson() => {
        'text': text,
        'options': options,
        'left': left,
        'right': right,
        'answer': answer,
        'working': working,
        'marking': marking,
      };

  factory Question.fromJson(Map<String, dynamic> j) => Question(
        text: toStr(j['text']),
        options: strList(j['options']),
        left: strList(j['left']),
        right: strList(j['right']),
        answer: toStr(j['answer']),
        working: toStr(j['working']),
        marking: toStr(j['marking']),
      );
}

class PaperSection {
  String heading;
  String type;
  int marksEach;
  int count;
  int? answerAny;
  String numbering; // empty = the paper's numbering, counted across sections
  String part; // heading of a new part that starts here, or empty
  String passage; // for passage sections: the text the questions are about
  List<Question> questions;

  PaperSection({
    required this.heading,
    required this.type,
    required this.marksEach,
    required this.count,
    this.answerAny,
    this.numbering = '',
    this.part = '',
    this.passage = '',
    List<Question>? questions,
  }) : questions = questions ?? <Question>[];

  Map<String, dynamic> toJson() => {
        'heading': heading,
        'type': type,
        'marksEach': marksEach,
        'count': count,
        'answerAny': answerAny,
        'numbering': numbering,
        'part': part,
        'passage': passage,
        'questions': questions.map((q) => q.toJson()).toList(),
      };

  factory PaperSection.fromJson(Map<String, dynamic> j) {
    final any = toInt(j['answerAny'], 0);
    return PaperSection(
      heading: toStr(j['heading']),
      type: toStr(j['type']),
      marksEach: toInt(j['marksEach'], 1),
      count: toInt(j['count'], 1),
      answerAny: any > 0 ? any : null,
      numbering: toStr(j['numbering']).trim(),
      part: toStr(j['part']).trim(),
      passage: toStr(j['passage']),
      questions: (j['questions'] as List? ?? [])
          .whereType<Map>()
          .map((q) => Question.fromJson(Map<String, dynamic>.from(q)))
          .toList(),
    );
  }
}

/// A generated question paper with its answer key.
class Paper {
  final String id;
  String code;
  String subject;
  String gradeTag;
  List<String> chapterIds;
  List<String> chapterNames;
  String templateName;
  String difficulty;
  String title;
  String subtitle;
  List<String> headerFields;
  String timeAllowed;
  int totalMarks;
  List<String> instructions;
  String numbering;
  List<PaperSection> sections;
  Status status;
  DateTime createdAt;

  Paper({
    required this.id,
    required this.code,
    required this.subject,
    this.gradeTag = '',
    List<String>? chapterIds,
    List<String>? chapterNames,
    this.templateName = '',
    this.difficulty = 'Medium',
    this.title = '',
    this.subtitle = '',
    List<String>? headerFields,
    this.timeAllowed = '',
    this.totalMarks = 0,
    List<String>? instructions,
    this.numbering = '1.',
    List<PaperSection>? sections,
    this.status = Status.none,
    DateTime? createdAt,
  })  : chapterIds = chapterIds ?? <String>[],
        chapterNames = chapterNames ?? <String>[],
        headerFields = headerFields ?? <String>[],
        instructions = instructions ?? <String>[],
        sections = sections ?? <PaperSection>[],
        createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'subject': subject,
        'gradeTag': gradeTag,
        'chapterIds': chapterIds,
        'chapterNames': chapterNames,
        'templateName': templateName,
        'difficulty': difficulty,
        'title': title,
        'subtitle': subtitle,
        'headerFields': headerFields,
        'timeAllowed': timeAllowed,
        'totalMarks': totalMarks,
        'instructions': instructions,
        'numbering': numbering,
        'sections': sections.map((s) => s.toJson()).toList(),
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Paper.fromJson(Map<String, dynamic> j) => Paper(
        id: toStr(j['id']),
        code: toStr(j['code']),
        subject: toStr(j['subject']),
        gradeTag: toStr(j['gradeTag']),
        chapterIds: strList(j['chapterIds']),
        chapterNames: strList(j['chapterNames']),
        templateName: toStr(j['templateName']),
        difficulty: toStr(j['difficulty']),
        title: toStr(j['title']),
        subtitle: toStr(j['subtitle']),
        headerFields: strList(j['headerFields']),
        timeAllowed: toStr(j['timeAllowed']),
        totalMarks: toInt(j['totalMarks']),
        instructions: strList(j['instructions']),
        numbering: toStr(j['numbering']).isEmpty ? '1.' : toStr(j['numbering']),
        sections: (j['sections'] as List? ?? [])
            .whereType<Map>()
            .map((s) => PaperSection.fromJson(Map<String, dynamic>.from(s)))
            .toList(),
        status: statusFromName(j['status'] as String?),
        createdAt: toDate(j['createdAt']),
      );
}
