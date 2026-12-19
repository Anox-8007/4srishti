import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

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

/// Saves the PDF file through Android's share sheet.
Future<void> sharePdf(String html, String name) async {
  // ignore: deprecated_member_use
  final bytes = await Printing.convertHtml(format: PdfPageFormat.a4, html: html);
  await Printing.sharePdf(bytes: bytes, filename: '$name.pdf');
}

Future<bool> saveTextFile(String text, String fileName) async {
  final path = await FilePicker.platform.saveFile(
    dialogTitle: 'Save backup',
    fileName: fileName,
    bytes: Uint8List.fromList(utf8.encode(text)),
  );
  return path != null;
}
