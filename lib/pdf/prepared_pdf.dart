/// A finished PDF waiting to be shared. [data] holds the file in the form the
/// platform needs: PDF bytes on Android, a browser File on the web.
class PreparedPdf {
  final String fileName;
  final Object data;
  const PreparedPdf(this.fileName, this.data);
}

/// A safe file name such as "Maths-MAT-0003-question-paper.pdf".
String pdfFileName(String subject, String code, bool answerKey) {
  final base = '$subject $code ${answerKey ? 'answer key' : 'question paper'}'
      .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return '$base.pdf';
}
