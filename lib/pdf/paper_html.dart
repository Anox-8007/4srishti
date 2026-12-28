import '../models.dart';
import '../numbering.dart';
import '../profile.dart';

/// Builds the printable pages as HTML. The system print engine turns them into
/// PDFs, which draws Hindi and Malayalam correctly.

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

final _frac = RegExp(r'(?<![\d/])(\d{1,3})/(\d{1,3})(?![\d/])');
final _blank = RegExp(r'_{3,}');

String _rich(String s, {required bool maths}) {
  var h = _esc(s.trim());
  h = h.replaceAllMapped(_blank, (_) => '<span class="blank"></span>');
  if (maths) {
    h = h.replaceAllMapped(
        _frac, (m) => '<span class="fr"><span>${m[1]}</span><span>${m[2]}</span></span>');
  }
  return h.replaceAll('\n', '<br>');
}

/// The label for a question: a section with its own numbering restarts at 1
/// ([inSection]); otherwise the paper's numbering runs across the sections that
/// have none of their own ([overall]).
String _label(Paper p, PaperSection s, int inSection, int overall) =>
    s.numbering.isNotEmpty ? formatNumber(s.numbering, inSection) : formatNumber(p.numbering, overall);

String _marks(PaperSection s) => s.marksEach > 0 ? '[${s.marksEach}]' : '';

/// The section bar, with a big part heading above it when a new part starts.
String _sectionBar(PaperSection s) {
  final part = s.part.isEmpty ? '' : '<div class="part">${_esc(s.part)}</div>';
  final marks = s.marksEach > 0 ? _sectionMarks(s) : '';
  return '$part<div class="sec"><span>${_esc(s.heading)}</span><span>$marks</span></div>';
}

String _optionLabel(int i) => '(${String.fromCharCode(97 + i)})';

String _sectionMarks(PaperSection s) {
  final counted = (s.answerAny != null && s.answerAny! < s.count) ? s.answerAny! : s.count;
  final total = counted * s.marksEach;
  final any = counted != s.count ? 'Any $counted of ${s.count} · ' : '';
  return '$any$counted × ${s.marksEach} = $total';
}

const _css = '''
@page{size:A4;margin:16mm 16mm 18mm}
*{box-sizing:border-box}
body{font-family:"Noto Sans","Noto Sans Devanagari","Noto Sans Malayalam","Segoe UI",Roboto,Arial,sans-serif;font-size:12.5pt;color:#111;line-height:1.5;margin:0}
.top{text-align:center;border-bottom:2px solid #111;padding-bottom:6px;margin-bottom:8px}
.school{font-size:15pt;font-weight:700;margin:0 0 2px}
.top h1{font-size:17pt;margin:0}.top h2{font-size:13pt;margin:2px 0 0;font-weight:500}
.tag{display:inline-block;border:1.5px solid #b00;color:#b00;font-weight:700;font-size:10pt;padding:1px 8px;margin-top:4px}
.meta{display:flex;justify-content:space-between;gap:12px;font-size:11.5pt;margin:6px 0}
.lines{display:flex;flex-wrap:wrap;gap:8px 24px;font-size:11.5pt;margin:10px 0 6px}
.lines span{flex:1 1 90px;border-bottom:1px solid #111;padding-bottom:2px}
.inst{border:1px solid #111;padding:6px 10px;font-size:11pt;margin:10px 0 14px}
.inst ol{margin:2px 0 0;padding-left:18px}
.sec{display:flex;justify-content:space-between;gap:12px;font-weight:700;background:#eee;padding:4px 8px;margin:16px 0 6px;break-after:avoid;-webkit-print-color-adjust:exact;print-color-adjust:exact}
.q{display:flex;gap:8px;margin:7px 0;break-inside:avoid}
.q .n{min-width:30px;font-weight:600}.q .t{flex:1}.q .m{min-width:36px;text-align:right;font-size:11pt}
.opts{display:grid;grid-template-columns:repeat(4,1fr);gap:2px 8px;margin-top:2px}
.opts.long{grid-template-columns:repeat(2,1fr)}
table.match{border-collapse:collapse;margin-top:4px}
table.match td{border:1px solid #999;padding:3px 10px;min-width:160px}
.blank{display:inline-block;width:80px;border-bottom:1px solid #111}
.space{height:56px}.space.big{height:96px}
.fr{display:inline-flex;flex-direction:column;vertical-align:middle;text-align:center;font-size:.85em;line-height:1.15;margin:0 2px}
.fr>span:first-child{border-bottom:1px solid currentColor;padding:0 2px}
.ans{font-weight:700}
.work{margin:3px 0 0;padding:4px 10px;border-left:3px solid #888;background:#f6f6f6;font-size:11.5pt;-webkit-print-color-adjust:exact;print-color-adjust:exact}
.mark{font-size:10.5pt;color:#444;margin-top:2px}
table.sum{width:100%;border-collapse:collapse;font-size:11pt;margin:6px 0 4px}
table.sum td,table.sum th{border:1px solid #111;padding:3px 6px;text-align:center}
.part{text-align:center;font-size:14pt;font-weight:700;text-decoration:underline;margin:22px 0 4px;break-after:avoid}
.passage{border:1px solid #111;padding:8px 12px;margin:6px 0 10px;line-height:1.7;break-inside:avoid}
.end{text-align:center;margin-top:18px;font-size:11pt}
.foot{margin-top:14px;border-top:1px solid #999;padding-top:4px;font-size:9pt;color:#555;display:flex;justify-content:space-between}
''';

/// Runs inside a hidden frame on the web: the browser draws the page (so Hindi
/// and Malayalam come out right), html2pdf turns it into A4 pages, and the
/// file goes back to the app through `parent.srishtiPdfDone`.
///
/// html2pdf is served with the app (tool/web, copied by patch_platforms.py), not
/// from another website: this frame can reach the app's saved data.
const _pdfScript = '''
<script src="html2pdf.bundle.min.js"
  onerror="parent.srishtiPdfDone(null,'The PDF tool could not load. Check the internet connection.')"></script>
<script>
window.addEventListener("load", function () {
  var go = function () {
    if (!window.html2pdf) return;
    html2pdf().set({
      margin: [12, 12, 14, 12],
      image: { type: "jpeg", quality: 0.95 },
      html2canvas: { scale: 1.7, useCORS: true, backgroundColor: "#ffffff" },
      jsPDF: { unit: "mm", format: "a4", orientation: "portrait" },
      pagebreak: { mode: ["css", "legacy"], avoid: [".q", ".sec", "tr", ".inst", ".top", ".work"] }
    }).from(document.body).outputPdf("blob")
      .then(function (b) { parent.srishtiPdfDone(b, null); })
      .catch(function (e) { parent.srishtiPdfDone(null, String(e)); });
  };
  (document.fonts && document.fonts.ready ? document.fonts.ready : Promise.resolve()).then(function () { setTimeout(go, 300); });
});
</script>''';

String _page(String title, String body, {bool autoPrint = false, bool forPdf = false}) => '''<!DOCTYPE html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${_esc(title)}</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Noto+Sans:wght@400;600;700&family=Noto+Sans+Devanagari:wght@400;600;700&family=Noto+Sans+Malayalam:wght@400;600;700&display=swap" rel="stylesheet">
<style>$_css${forPdf ? 'body{width:186mm;background:#fff}.foot{margin-top:10px}' : ''}</style></head><body>
$body
${forPdf ? _pdfScript : autoPrint ? '<script>window.addEventListener("load",function(){setTimeout(function(){window.print()},600)})</script>' : ''}
</body></html>''';

bool _isMaths(Paper p) {
  final s = p.subject.toLowerCase();
  return s.contains('math') || s.contains('science');
}

/// Whether a header line of the sample paper, such as "Name of student" or
/// "कक्षा", asks for this. Whole words, so "Teacher's name" isn't the child's.
final _nameField = RegExp(
    r"^((full\s+|student'?s?'?\s+|child'?s?\s+|pupil'?s?\s+)?name(\s+of\s+(the\s+)?(student|child|pupil))?|(छात्र का |विद्यार्थी का )?नाम|(കുട്ടിയുടെ )?പേര്?)$",
    caseSensitive: false);
final _classField = RegExp(
    r'^((class|grade|std\.?|standard)(\s*(and|&|/|-)?\s*(sec\.?|section|div\.?|division))?|कक्षा|ക്ലാസ്സ?്?)$',
    caseSensitive: false);
final _schoolField = RegExp(r"^((name\s+of\s+(the\s+)?)?school(\s+name)?|विद्यालय|സ്കൂൾ)$", caseSensitive: false);

/// The lines for the child's details. Known ones are printed, in the sample's
/// own words where it has a line for them; the others stay blank to write on.
String _headerLines(Paper p, PaperHeading heading) {
  final known = [(_nameField, 'Name', heading.name), (_classField, 'Class', heading.className)];
  final used = <String>{};
  final lines = <(String, String)>[];
  for (final field in p.headerFields) {
    final f = field.replaceAll(RegExp(r'[\s:._-]+$'), '').trim();
    if (heading.school.isNotEmpty && _schoolField.hasMatch(f)) continue; // printed above the title
    final match = known.where((k) => k.$1.hasMatch(f)).firstOrNull;
    if (match != null) used.add(match.$2);
    final value = match?.$3 ?? '';
    lines.add((value.isEmpty ? field : f, value));
  }
  // Lines the sample doesn't have: the name first, the class right after it.
  if (heading.name.isNotEmpty && !used.contains('Name')) lines.insert(0, ('Name', heading.name));
  if (heading.className.isNotEmpty && !used.contains('Class')) {
    final afterName = lines.indexWhere((l) => l.$2 == heading.name && heading.name.isNotEmpty) + 1;
    lines.insert(afterName, ('Class', heading.className));
  }
  if (lines.isEmpty) return '';
  return '<div class="lines">'
      '${lines.map((l) => '<span>${_esc(l.$1)}:${l.$2.isEmpty ? '' : ' <b>${_esc(l.$2)}</b>'}</span>').join()}</div>';
}

/// The school, unless the sample paper's own title already has it.
String _schoolLine(Paper p, String school) =>
    school.isEmpty || '${p.title}\n${p.subtitle}'.toLowerCase().contains(school.toLowerCase())
        ? ''
        : '<div class="school">${_esc(school)}</div>';

String _header(Paper p, {required bool key, String school = ''}) {
  final b = StringBuffer();
  b.write('<div class="top">${_schoolLine(p, school)}<h1>${_esc(p.title.isEmpty ? p.templateName : p.title)}${key ? ' · Answer key' : ''}</h1>');
  final sub = p.subtitle.isEmpty ? '${p.subject} · ${p.gradeTag}' : p.subtitle;
  b.write('<h2>${_esc(sub)}</h2>');
  if (key) b.write('<div class="tag">FOR PARENT · DO NOT GIVE TO STUDENT</div>');
  b.write('</div>');
  b.write('<div class="meta"><span>Chapters: ${_esc(p.chapterNames.join(', '))}</span>');
  if (p.timeAllowed.isNotEmpty && !key) b.write('<span>Time: ${_esc(p.timeAllowed)}</span>');
  if (key) b.write('<span>Difficulty: ${_esc(p.difficulty)}</span>');
  if (p.totalMarks > 0) b.write('<span>Maximum marks: ${p.totalMarks}</span>');
  b.write('</div>');
  return b.toString();
}

String _footer(Paper p, {required bool key}) =>
    '<div class="foot"><span>Paper ID: ${_esc(p.code)} · ${key ? 'Matches the question paper with the same ID' : 'Format: ${_esc(p.templateName)}'}</span>'
    '<span>Generated ${formatDate(p.createdAt)}</span></div>';

String questionPaperHtml(Paper p,
    {PaperHeading heading = PaperHeading.none, bool autoPrint = false, bool forPdf = false}) {
  final maths = _isMaths(p);
  final b = StringBuffer(_header(p, key: false, school: heading.school));
  b.write(_headerLines(p, heading));
  if (p.instructions.isNotEmpty) {
    b.write('<div class="inst"><b>General instructions</b><ol>');
    for (final i in p.instructions) {
      b.write('<li>${_esc(i)}</li>');
    }
    b.write('</ol></div>');
  }
  var n = 0;
  for (final s in p.sections) {
    b.write(_sectionBar(s));
    if (s.passage.isNotEmpty) b.write('<div class="passage">${_rich(s.passage, maths: false)}</div>');
    final writeSpace = s.type == 'short' || s.type == 'long' || s.type == 'picture' || s.type == 'passage';
    var inSection = 0;
    for (final q in s.questions) {
      if (s.numbering.isEmpty) n++;
      inSection++;
      b.write('<div class="q"><span class="n">${_esc(_label(p, s, inSection, n))}</span><div class="t">');
      b.write(_rich(q.text, maths: maths));
      if (q.options.isNotEmpty) {
        final long = q.options.any((o) => o.length > 18);
        b.write('<div class="opts${long ? ' long' : ''}">');
        for (var i = 0; i < q.options.length; i++) {
          b.write('<span>${_optionLabel(i)} ${_rich(q.options[i], maths: maths)}</span>');
        }
        b.write('</div>');
      }
      if (q.left.isNotEmpty) {
        b.write('<table class="match">');
        final rows = q.left.length > q.right.length ? q.left.length : q.right.length;
        for (var i = 0; i < rows; i++) {
          final l = i < q.left.length ? '${i + 1}. ${q.left[i]}' : '';
          final r = i < q.right.length ? '${_optionLabel(i)} ${q.right[i]}' : '';
          b.write('<tr><td>${_rich(l, maths: maths)}</td><td>${_rich(r, maths: maths)}</td></tr>');
        }
        b.write('</table>');
      }
      if (writeSpace) b.write('<div class="space${s.type == 'long' ? ' big' : ''}"></div>');
      b.write('</div><span class="m">${_marks(s)}</span></div>');
    }
  }
  b.write('<div class="end">— End of question paper —</div>');
  b.write(_footer(p, key: false));
  return _page('${p.subject} ${p.code} question paper', b.toString(), autoPrint: autoPrint, forPdf: forPdf);
}

String answerKeyHtml(Paper p, {bool autoPrint = false, bool forPdf = false}) {
  final maths = _isMaths(p);
  final b = StringBuffer(_header(p, key: true));
  b.write('<table class="sum"><tr><th>Section</th>');
  for (var i = 0; i < p.sections.length; i++) {
    b.write('<th>${i + 1}</th>');
  }
  b.write('<th>Total</th></tr><tr><td>Marks</td>');
  for (final s in p.sections) {
    final counted = (s.answerAny != null && s.answerAny! < s.count) ? s.answerAny! : s.count;
    b.write('<td>${counted * s.marksEach}</td>');
  }
  b.write('<td><b>${p.totalMarks}</b></td></tr><tr><td>Child\'s score</td>');
  for (var i = 0; i <= p.sections.length; i++) {
    b.write('<td></td>');
  }
  b.write('</tr></table>');

  var n = 0;
  for (final s in p.sections) {
    b.write(_sectionBar(s));
    var inSection = 0;
    for (final q in s.questions) {
      if (s.numbering.isEmpty) n++;
      inSection++;
      b.write('<div class="q"><span class="n">${_esc(_label(p, s, inSection, n))}</span><div class="t">');
      b.write('<span class="ans">${_rich(q.answer, maths: maths)}</span>');
      if (q.working.trim().isNotEmpty) {
        b.write('<div class="work">${_rich(q.working, maths: maths)}</div>');
      }
      if (q.marking.trim().isNotEmpty) {
        b.write('<div class="mark"><b>Marking:</b> ${_rich(q.marking, maths: maths)}</div>');
      }
      b.write('</div><span class="m">${_marks(s)}</span></div>');
    }
  }
  b.write(_footer(p, key: true));
  return _page('${p.subject} ${p.code} answer key', b.toString(), autoPrint: autoPrint, forPdf: forPdf);
}
