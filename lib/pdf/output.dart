/// Opens a paper as a PDF and saves backup files, using the right method for
/// Android (system print engine) or the web (the browser's print dialog).
library;

export 'output_io.dart' if (dart.library.js_interop) 'output_web.dart';
