import 'dart:js_interop';

import 'package:web/web.dart' as web;

const bool isWebOutput = true;

String _blobUrl(String content, String type) {
  final blob = web.Blob(<JSAny>[content.toJS].toJS, web.BlobPropertyBag(type: type));
  return web.URL.createObjectURL(blob);
}

/// Opens the page in a new tab and shows the browser's print dialog. On an
/// iPhone, choose Print, then share and save as PDF.
Future<void> openPrintable(String html, String name) async {
  final url = _blobUrl(html, 'text/html');
  final win = web.window.open(url, '_blank');
  if (win == null) {
    // Pop-up blocked: open in the same tab instead.
    web.window.location.href = url;
  }
}

Future<void> sharePdf(String html, String name) => openPrintable(html, name);

Future<bool> saveTextFile(String text, String fileName) async {
  final url = _blobUrl(text, 'application/json');
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body?.append(a);
  a.click();
  a.remove();
  return true;
}
