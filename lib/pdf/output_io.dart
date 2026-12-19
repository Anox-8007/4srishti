import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import 'prepared_pdf.dart';

const bool isWebOutput = false;

/// Turns the page into a PDF with Android's print engine and opens the print
/// screen, where it can be printed or saved as a PDF.
Future<void> openPrintable(String html, String name) async {
  await Printing.layoutPdf(
    name: name,
    format: PdfPageFormat.a4,
    // ignore: deprecated_member_use
    onLayout: (format) => Printing.convertHtml(format: format, html: html),
  );
}

/// Makes the PDF file from the page.
Future<PreparedPdf> preparePdf(String html, String fileName) async {
  // ignore: deprecated_member_use
  final bytes = await Printing.convertHtml(format: PdfPageFormat.a4, html: html);
  return PreparedPdf(fileName, bytes);
}

/// Opens Android's share sheet with the PDF file.
Future<void> sharePreparedPdf(PreparedPdf pdf) =>
    Printing.sharePdf(bytes: pdf.data as Uint8List, filename: pdf.fileName);

Future<bool> saveTextFile(String text, String fileName) async {
  final path = await FilePicker.platform.saveFile(
    dialogTitle: 'Save backup',
    fileName: fileName,
    bytes: Uint8List.fromList(utf8.encode(text)),
  );
  return path != null;
}
