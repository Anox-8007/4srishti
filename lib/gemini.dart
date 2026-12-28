import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'games.dart';
import 'models.dart';

class GeminiException implements Exception {
  final String message;
  GeminiException(this.message);
  @override
  String toString() => message;
}

/// A photo or PDF picked by the parent.
class PickedDoc {
  final String name;
  final Uint8List bytes;
  PickedDoc(this.name, this.bytes);

  String get mime {
    final n = name.toLowerCase();
    if (n.endsWith('.pdf')) return 'application/pdf';
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    if (n.endsWith('.heic') || n.endsWith('.heif')) return 'image/heic';
    return 'image/jpeg';
  }
}

/// What Gemini read from textbook pages, before the parent confirms it.
class ChapterDraft {
  String subject;
  String name;
  String topic;
  String language;
  int pages;
  List<String> concepts;
  String text;
  ChapterDraft({
    required this.subject,
    required this.name,
    required this.topic,
    required this.language,
    required this.pages,
    required this.concepts,
    required this.text,
  });
}

/// The AI service. Only Gemini for now; the rest of the app talks to this
/// class alone, so another service (Ollama) can be added later.
class Gemini {
  final String apiKey;
  final String model;
  Gemini(this.apiKey, this.model);

  static const _base = 'https://generativelanguage.googleapis.com/v1beta';
  static const _maxChunkBytes = 12 * 1024 * 1024; // stays under the 20 MB request limit

  Future<Map<String, dynamic>> _generate(
    String prompt, {
    List<PickedDoc> docs = const [],
    double temperature = 0.4,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw GeminiException('Add your Gemini API key in Settings first.');
    }
    final parts = <Map<String, dynamic>>[
      for (final d in docs)
        {
          'inlineData': {'mimeType': d.mime, 'data': base64Encode(d.bytes)}
        },
      {'text': prompt},
    ];
    final body = jsonEncode({
      'contents': [
        {'role': 'user', 'parts': parts}
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': temperature,
      },
    });

    http.Response res;
    try {
      res = await http
          .post(
            Uri.parse('$_base/models/$model:generateContent'),
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey.trim(),
            },
            body: body,
          )
          .timeout(const Duration(minutes: 5));
    } catch (e) {
      throw GeminiException('Couldn\'t reach Gemini. Check the internet connection and try again.');
    }

    final raw = utf8.decode(res.bodyBytes);
    if (res.statusCode != 200) {
      String detail = '';
      try {
        detail = toStr((jsonDecode(raw) as Map)['error']?['message']);
      } catch (_) {}
      switch (res.statusCode) {
        case 429:
          throw GeminiException('The Gemini free-tier limit was reached. Wait a minute, then try again.');
        case 404:
          throw GeminiException('Gemini doesn\'t know the model "$model". Change the model name in Settings.');
        case 400:
        case 401:
        case 403:
          throw GeminiException(detail.isEmpty
              ? 'Gemini refused the request. Check the API key in Settings.'
              : 'Gemini said: $detail');
        default:
          throw GeminiException('Gemini returned error ${res.statusCode}. ${detail.isEmpty ? 'Try again.' : detail}');
      }
    }

    final data = jsonDecode(raw) as Map<String, dynamic>;
    final candidates = data['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      final reason = toStr(data['promptFeedback']?['blockReason']);
      throw GeminiException('Gemini returned no answer${reason.isEmpty ? '' : ' ($reason)'}. Try again.');
    }
    final content = (candidates.first as Map)['content'] as Map?;
    final text = ((content?['parts'] as List?) ?? [])
        .map((p) => toStr((p as Map)['text']))
        .join();
    return _parseJson(text);
  }

  Map<String, dynamic> _parseJson(String text) {
    var t = text.trim();
    final start = t.indexOf('{');
    final end = t.lastIndexOf('}');
    if (start < 0 || end <= start) {
      throw GeminiException('Gemini\'s answer wasn\'t in the expected format. Try again.');
    }
    t = t.substring(start, end + 1);
    try {
      final v = jsonDecode(t);
      if (v is Map<String, dynamic>) return v;
    } catch (_) {}
    throw GeminiException('Gemini\'s answer wasn\'t in the expected format. Try again.');
  }

  /// Splits uploads into requests small enough for Gemini.
  List<List<PickedDoc>> _chunks(List<PickedDoc> docs) {
    final out = <List<PickedDoc>>[];
    var current = <PickedDoc>[];
    var size = 0;
    for (final d in docs) {
      if (d.bytes.length > _maxChunkBytes) {
        throw GeminiException('"${d.name}" is too large (over 12 MB). Use a smaller photo or split the PDF.');
      }
      if (current.isNotEmpty && size + d.bytes.length > _maxChunkBytes) {
        out.add(current);
        current = [];
        size = 0;
      }
      current.add(d);
      size += d.bytes.length;
    }
    if (current.isNotEmpty) out.add(current);
    return out;
  }

  Future<void> testConnection() async {
    final r = await _generate('Reply with this JSON only: {"ok": true}', temperature: 0);
    if (r['ok'] != true) throw GeminiException('Gemini answered, but not as expected.');
  }

  // ---------- Textbook chapters ----------

  Future<ChapterDraft> readChapter(List<PickedDoc> docs, List<String> subjects, String gradeTag) async {
    ChapterDraft? draft;
    for (final chunk in _chunks(docs)) {
      final j = await _generate('''
You are helping a parent build a library of their child's textbook chapters ($gradeTag).
The attached files are photos or PDF pages from ONE chapter of a school textbook.

Return JSON only, in exactly this shape:
{
  "subject": one of ${jsonEncode(subjects)},
  "chapter": "the chapter title as printed (keep its original script)",
  "topic": "the main topic of these pages, in a few words",
  "language": "English" or "Hindi" or "Malayalam",
  "pageCount": number of textbook pages in the files,
  "concepts": ["key concepts, facts, words or skills a test could ask about"],
  "text": "a faithful transcription of ALL the text on the pages"
}

Rules for "text":
- Keep headings, paragraphs, examples, word meanings, exercises and activities.
- Keep Hindi and Malayalam in their own script. Never transliterate or translate.
- Write fractions as 3/4, and keep units and numbers exactly as printed.
- Describe each picture or diagram briefly in square brackets, e.g. [Picture: parts of a plant].
''', docs: chunk, temperature: 0.1);

      final part = ChapterDraft(
        subject: toStr(j['subject']),
        name: toStr(j['chapter']),
        topic: toStr(j['topic']),
        language: toStr(j['language']),
        pages: toInt(j['pageCount'], chunk.length),
        concepts: strList(j['concepts']),
        text: toStr(j['text']),
      );
      if (draft == null) {
        draft = part;
      } else {
        draft.text = '${draft.text}\n\n${part.text}';
        draft.pages += part.pages;
        draft.concepts = {...draft.concepts, ...part.concepts}.toList();
      }
    }
    final d = draft!;
    if (!subjects.contains(d.subject)) {
      d.subject = subjects.firstWhere(
        (s) => s.toLowerCase() == d.subject.toLowerCase(),
        orElse: () => subjects.first,
      );
    }
    if (d.language.isEmpty) d.language = 'English';
    return d;
  }

  // ---------- Sample papers ----------

  Future<StyleTemplate> readSamplePaper(List<PickedDoc> docs, List<String> subjects) async {
    final j = await _generate('''
The attached files are a sample school question paper or worksheet. Work out its
FORMAT exactly, so that new papers can be made in the same format. Do not solve it.

The files may hold more than one part or worksheet (for example a main paper, then
an unseen passage, then a revision sheet), and pages may be out of order. Include
EVERY section from EVERY page. Do not skip a part because it is numbered differently
from the rest. Put the sections in reading order; if the pages are out of order, use
the printed section numbers (I, II, III or 1, 2, 3) to put them right.

Return JSON only, in exactly this shape:
{
  "subject": one of ${jsonEncode(subjects)},
  "name": "a short name for this format, e.g. Unit test 2 or Term 1 exam",
  "title": "the main heading printed at the top",
  "subtitle": "the second heading line (subject, class), or empty",
  "headerFields": ["fill-in lines printed in the header, e.g. Name, Roll no., Date, Section"],
  "timeAllowed": "e.g. 1 hour, or empty",
  "totalMarks": number (maximum marks printed on the paper, or 0 if none is printed),
  "instructions": ["each general instruction, in the paper's own language and script"],
  "numbering": "the most common way questions are numbered, written for question 1: e.g. 1. or Q1. or i) or (a)",
  "sections": [
    {
      "part": "if a new part or worksheet with its own big heading starts at this section (e.g. अपठित गद्यांश, मूल्यांकन, Revision), that heading; otherwise empty",
      "heading": "the section heading exactly as printed, including its own number such as IV. or 3.",
      "type": one of "mcq", "fill_blanks", "true_false", "match", "one_word", "short", "long", "picture", "passage", "other",
      "count": number of questions printed in this section,
      "marksEach": marks for each question, or 0 if no marks are printed,
      "answerAny": if the section says "answer any N", that N; otherwise 0,
      "optionsCount": for mcq, how many options each question has; otherwise 0,
      "numbering": "how the questions INSIDE this section are numbered, written for the first one, copied exactly: e.g. i) or 1. or (a) or क) or १) ; empty if they have no numbers",
      "style": "one sentence on how the questions look (option labels, word limits, blanks, tables, word choices in brackets)",
      "example": "one question copied from this section"
    }
  ]
}

Rules:
- Use type "passage" for a reading passage (such as अपठित गद्यांश or a poem) followed
  by questions about it. Count the questions under the passage, not the passage itself.
- If one question has sub-parts (a), (b), count it once and mention the sub-parts in "style".
- Count questions carefully.
''', docs: docs, temperature: 0.1);

    final t = StyleTemplate.fromJson({...j, 'id': newId()});
    if (!subjects.contains(t.subject)) {
      t.subject = subjects.firstWhere(
        (s) => s.toLowerCase() == t.subject.toLowerCase(),
        orElse: () => subjects.first,
      );
    }
    if (t.name.isEmpty) t.name = t.title.isEmpty ? 'Sample paper format' : t.title;
    if (t.totalMarks <= 0) t.totalMarks = t.computedTotal;
    return t;
  }

  // ---------- Paper generation ----------

  Future<List<PaperSection>> generatePaper({
    required StyleTemplate template,
    required List<Chapter> chapters,
    required String difficulty,
  }) async {
    final perChapter = (120000 / chapters.length).floor();
    final material = chapters.map((c) {
      final body = c.text.length > perChapter ? c.text.substring(0, perChapter) : c.text;
      return '### Chapter: ${c.name}\nTopic: ${c.topic}\nKey concepts: ${c.concepts.join(', ')}\n$body';
    }).join('\n\n');

    final format = template.sections.asMap().entries.map((e) {
      final s = e.value;
      return {
        'section': e.key + 1,
        'heading': s.heading,
        'type': s.type,
        'questions': s.count,
        'marksEach': s.marksEach,
        if (s.answerAny != null) 'studentAnswersAny': s.answerAny,
        if (s.type == 'mcq') 'optionsPerQuestion': s.optionsCount,
        'style': s.style,
        'exampleFromSample': s.example,
        if (s.type == 'passage') 'needsPassage': true,
      };
    }).toList();

    final language = chapters.map((c) => c.language).firstWhere((l) => l.isNotEmpty, orElse: () => 'English');
    String feedback = '';

    for (var attempt = 1; attempt <= 3; attempt++) {
      final j = await _generate('''
Write a NEW question paper for a ${template.gradeTag.isEmpty ? 'Grade 4' : template.gradeTag} student,
subject ${template.subject}. Difficulty: $difficulty.

The paper MUST follow this format exactly: the same sections in the same order,
EXACTLY the number of questions given for each section, the same question types,
and the same style as the example from the sample paper:
${jsonEncode(format)}

Use ONLY the chapter material below. Questions must be new (do not copy the
textbook exercises word for word), clear, age-appropriate and have one correct answer.
Write the paper in $language${language == 'English' ? '' : ' using its own script'}.
Difficulty $difficulty means: Easy = direct recall; Medium = mix of recall and
understanding; Hard = more application and reasoning, still within the syllabus.

For a section with "needsPassage", first write a NEW short reading passage of
4 to 8 simple sentences (a little story or description, like the sample's), then the
questions, which must be answerable from that passage. Put it in the section's
"passage". For every other section "passage" is "".

For each question give:
- "text": the question. Use ____ (four underscores) for a blank. Write fractions as 3/4.
  If a question needs a picture, describe it in words inside the question instead.
- "options": for mcq, exactly the required number of options WITHOUT labels like (a); otherwise [].
- "left" and "right": for match questions, the two columns (right column shuffled); otherwise [].
- "answer": the correct answer (for mcq, the option label and text, e.g. "(b) 3/6").
- "working": for Maths and Science, short step-by-step working a 9-year-old can follow,
  one step per line; for other subjects a one-line explanation or "".
- "marking": a short note for the parent on how to award the marks.

Return JSON only:
{"sections": [{"passage": "", "questions": [ {"text": "", "options": [], "left": [], "right": [], "answer": "", "working": "", "marking": ""} ]}]}
$feedback

CHAPTER MATERIAL:
$material
''', temperature: 0.7);

      final sections = _toSections(j, template);
      final problem = checkFormat(sections, template);
      if (problem == null) return sections;
      feedback = '\nYOUR PREVIOUS ATTEMPT WAS WRONG: $problem. Fix this and follow the format exactly.';
      if (attempt == 3) {
        throw GeminiException('Gemini couldn\'t match the paper format after 3 tries ($problem). Try again.');
      }
    }
    throw GeminiException('Generation failed. Try again.');
  }

  List<PaperSection> _toSections(Map<String, dynamic> j, StyleTemplate t) {
    final raw = (j['sections'] as List? ?? []).whereType<Map>().toList();
    final out = <PaperSection>[];
    for (var i = 0; i < raw.length; i++) {
      final qs = (raw[i]['questions'] as List? ?? [])
          .whereType<Map>()
          .map((q) => Question.fromJson(Map<String, dynamic>.from(q)))
          .toList();
      final ts = i < t.sections.length ? t.sections[i] : null;
      out.add(PaperSection(
        heading: ts?.heading ?? 'Section ${i + 1}',
        type: ts?.type ?? 'other',
        marksEach: ts?.marksEach ?? 1,
        count: ts?.count ?? qs.length,
        answerAny: ts?.answerAny,
        numbering: ts?.numbering ?? '',
        part: ts?.part ?? '',
        passage: toStr(raw[i]['passage']).trim(),
        questions: qs,
      ));
    }
    return out;
  }

  // ---------- Games ----------

  /// Makes every game for one chapter in a single request.
  Future<GamePack> makeGamePack(Chapter c, String gradeTag) async {
    const maxText = 60000;
    final body = c.text.length > maxText ? c.text.substring(0, maxText) : c.text;
    final language = c.language.isEmpty ? 'English' : c.language;
    final script = language == 'English' ? '' : ', in its own script (never transliterate)';
    final j = await _generate('''
You make fun learning games for a young child ($gradeTag) from ONE textbook chapter.
Use only facts from the chapter below. Keep every line short, simple and friendly,
and right for the child's age. Write everything in $language$script.

### Chapter: ${c.name}
Subject: ${c.subject}
Topic: ${c.topic}
Key concepts: ${c.concepts.join(', ')}
$body

Return JSON only, in exactly this shape:
{
  "quiz": [ 10 items: {"q": "question", "options": ["4 short options"], "answer": index of the right option (0-3), "explain": "one cheerful sentence saying why"} ],
  "cards": [ 10 items: {"front": "a word, term or question", "back": "its meaning or answer, under 15 words"} ],
  "pairs": [ 6 items: {"left": "1 to 4 words", "right": "1 to 4 words that go with it"} ],
  "truths": [ 10 items: {"statement": "a short sentence", "true": true or false, "explain": "one short sentence giving the right fact"} ]
}

Rules:
- Exactly one option is right in each quiz item. Put the right option in a different position each time.
- Every left and every right in "pairs" is different from the others, so each has only one match.
- About half of "truths" are true and half are false. A false one changes one fact; it is never a trick question.
- No questions about page numbers, pictures you cannot see, or the book itself.
''', temperature: 0.7);
    final pack = GamePack.fromJson(j, chapterId: c.id);
    if (!pack.isPlayable) {
      throw GeminiException('Gemini couldn\'t make games from this chapter. Try again, or add more pages to it.');
    }
    return pack;
  }
}

/// Checks a generated paper against its template. Returns null when it matches.
String? checkFormat(List<PaperSection> sections, StyleTemplate t) {
  if (sections.length != t.sections.length) {
    return 'it had ${sections.length} sections but the format has ${t.sections.length}';
  }
  for (var i = 0; i < t.sections.length; i++) {
    final want = t.sections[i];
    final got = sections[i];
    if (got.questions.length != want.count) {
      return 'section ${i + 1} ("${want.heading}") had ${got.questions.length} questions but needs exactly ${want.count}';
    }
    if (want.type == 'passage' && got.passage.isEmpty) {
      return 'section ${i + 1} ("${want.heading}") needs a reading passage in "passage"';
    }
    for (var q = 0; q < got.questions.length; q++) {
      final question = got.questions[q];
      if (question.text.trim().isEmpty) return 'section ${i + 1} question ${q + 1} was empty';
      if (want.type == 'mcq' && question.options.length != want.optionsCount) {
        return 'section ${i + 1} question ${q + 1} had ${question.options.length} options but needs ${want.optionsCount}';
      }
      if (question.answer.trim().isEmpty) return 'section ${i + 1} question ${q + 1} had no answer';
    }
  }
  return null;
}
