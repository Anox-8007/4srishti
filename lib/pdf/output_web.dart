import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'prepared_pdf.dart';

const bool isWebOutput = true;

String _blobUrl(JSAny content, String type) {
  final blob = web.Blob(<JSAny>[content].toJS, web.BlobPropertyBag(type: type));
  return web.URL.createObjectURL(blob);
}

/// Opens the page in a new tab to read it on screen.
Future<void> openPrintable(String html, String name) async {
  final url = _blobUrl(html.toJS, 'text/html');
  final win = web.window.open(url, '_blank');
  if (win == null) {
    // Pop-up blocked: open in the same tab instead.
    web.window.location.href = url;
  }
}

/// Makes a real PDF file. The page loads in a hidden frame, where the browser
/// draws it and html2pdf turns it into A4 pages; the frame hands the file back
/// through `srishtiPdfDone`.
Future<PreparedPdf> preparePdf(String html, String fileName) async {
  final done = Completer<web.Blob>();
  void finished(JSAny? blob, JSAny? error) {
    if (done.isCompleted) return;
    if (blob != null) {
      done.complete(blob as web.Blob);
    } else {
      final message = error == null ? 'The PDF couldn\'t be made.' : (error as JSString).toDart;
      done.completeError(Exception(message));
    }
  }

  globalContext.setProperty('srishtiPdfDone'.toJS, finished.toJS);
  final frame = web.document.createElement('iframe') as web.HTMLIFrameElement;
  frame.setAttribute(
    'style',
    'position:fixed;left:-10000px;top:0;width:794px;height:1123px;border:0;background:#fff',
  );
  frame.setAttribute('aria-hidden', 'true');
  frame.setAttribute('srcdoc', html);
  web.document.body?.append(frame);
  try {
    final blob = await done.future.timeout(
      const Duration(seconds: 90),
      onTimeout: () => throw Exception('Making the PDF took too long. Try again.'),
    );
    final file = web.File(
      <JSAny>[blob].toJS,
      fileName,
      web.FilePropertyBag(type: 'application/pdf'),
    );
    return PreparedPdf(fileName, file);
  } finally {
    frame.remove();
  }
}

/// Opens the iPhone (or Android browser) share sheet with the PDF file, where
/// it can be printed, saved to Files or sent on. Falls back to downloading it.
/// Call this straight from a tap: browsers only allow sharing during one.
Future<void> sharePreparedPdf(PreparedPdf pdf) async {
  final file = pdf.data as web.File;
  final data = web.ShareData(files: <web.File>[file].toJS, title: pdf.fileName);
  final nav = web.window.navigator;
  var canShare = false;
  try {
    canShare = nav.canShare(data);
  } catch (_) {}
  if (canShare) {
    try {
      await nav.share(data).toDart;
      return;
    } catch (e) {
      if ('$e'.contains('AbortError')) return; // the parent closed the share sheet
    }
  }
  _download(file, pdf.fileName);
}

void _download(JSAny blob, String fileName) {
  final url = web.URL.createObjectURL(blob as web.Blob);
  final a = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = fileName;
  web.document.body?.append(a);
  a.click();
  a.remove();
}

Future<bool> saveTextFile(String text, String fileName) async {
  final url = _blobUrl(text.toJS, 'application/json');
  final a = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = fileName;
  web.document.body?.append(a);
  a.click();
  a.remove();
  return true;
}
