import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// The folder name is repeated in the backup rules in tool/patch_platforms.py.
Future<File> _file(String name) async =>
    File('${(await getApplicationSupportDirectory()).path}/private/$name');

/// The saved value, or null if there is none or it can't be read.
Future<String?> readPrivate(String name) async {
  try {
    final f = await _file(name);
    return await f.exists() ? await f.readAsString() : null;
  } catch (_) {
    return null;
  }
}

/// True once the value is safely on disk.
Future<bool> writePrivate(String name, String value) async {
  try {
    final f = await _file(name);
    await f.parent.create(recursive: true);
    // Written aside and renamed, so a crash can't leave half a value.
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(value, flush: true);
    await tmp.rename(f.path);
    return true;
  } catch (_) {
    return false;
  }
}
