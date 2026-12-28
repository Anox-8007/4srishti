/// Small files kept out of phone backups (see the backup rules that
/// tool/patch_platforms.py writes): the Gemini key and this device's sync id.
///
/// The web has no phone backup, so there [readPrivate] gives null and
/// [writePrivate] false, and callers keep the value with the other app data.
library;

export 'private_files_io.dart' if (dart.library.js_interop) 'private_files_web.dart';
