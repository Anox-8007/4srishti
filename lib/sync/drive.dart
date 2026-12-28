import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;

import '../models.dart';
import 'merge.dart';

/// Google refused the access token: it ran out or was withdrawn.
class DriveAuthException implements Exception {}

/// The file is gone, for example because another device joined two copies.
class DriveMissingException implements Exception {}

class DriveException implements Exception {
  final String message;
  DriveException(this.message);
  @override
  String toString() => message;
}

class DriveFile {
  final String id;
  final String version;
  const DriveFile(this.id, this.version);
}

/// Reads and writes the one file in the app's hidden Drive folder.
class DriveClient {
  DriveClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  static const fileName = 'srishti-papers.json.gz';
  static const _api = 'https://www.googleapis.com/drive/v3';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3';

  Future<http.Response> _send(String token, String method, String url, {Uint8List? body, String? type}) async {
    final request = http.Request(method, Uri.parse(url))..headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = type!;
      request.bodyBytes = body;
    }
    final res = await _http.send(request).then(http.Response.fromStream).timeout(const Duration(minutes: 2));
    if (res.statusCode >= 200 && res.statusCode < 300) return res;
    if (res.statusCode == 401) throw DriveAuthException();
    if (res.statusCode == 404) throw DriveMissingException();
    var reason = '';
    try {
      final error = (jsonDecode(res.body) as Map)['error'] as Map;
      reason = toStr(((error['errors'] as List?)?.firstOrNull as Map?)?['reason']);
      if (reason.isEmpty) reason = toStr(error['status']);
    } catch (_) {}
    throw DriveException(switch (reason) {
      'storageQuotaExceeded' => 'This Google account\'s storage is full. Free some space, then sync again.',
      'insufficientPermissions' ||
      'insufficientFilePermissions' =>
        'Google Drive permission is missing. Sign out, sign in again and allow it.',
      'accessNotConfigured' || 'SERVICE_DISABLED' => 'Google Drive isn\'t turned on for this app yet.',
      _ => 'Google Drive had a problem (${res.statusCode}). It will be tried again.',
    });
  }

  /// The signed-in person's email and name.
  Future<({String email, String name})> account(String token) async {
    final res = await _send(token, 'GET', '$_api/about?fields=user(emailAddress,displayName)');
    final user = (jsonDecode(utf8.decode(res.bodyBytes)) as Map)['user'] as Map? ?? {};
    return (email: toStr(user['emailAddress']), name: toStr(user['displayName']));
  }

  /// The app's files, oldest first. Normally none or one.
  Future<List<DriveFile>> find(String token) async {
    final q = Uri.encodeQueryComponent("name = '$fileName' and trashed = false");
    final res = await _send(token, 'GET',
        '$_api/files?spaces=appDataFolder&q=$q&orderBy=createdTime&pageSize=20&fields=files(id,version)');
    return [
      for (final f in ((jsonDecode(res.body) as Map)['files'] as List? ?? []).whereType<Map>())
        DriveFile(toStr(f['id']), toStr(f['version'])),
    ];
  }

  Future<CloudDoc> download(String token, String id) async {
    final res = await _send(token, 'GET', '$_api/files/$id?alt=media');
    final CloudDoc doc;
    try {
      final text = utf8.decode(GZipDecoder().decodeBytes(res.bodyBytes));
      final json = Map<String, dynamic>.from(jsonDecode(text) as Map);
      if (json['app'] != 'srishti-papers') throw const FormatException();
      doc = CloudDoc.fromJson(json);
    } catch (_) {
      // Never overwritten: the data may still be recoverable.
      throw DriveException('The copy in Google Drive couldn\'t be read, so it was left as it is.');
    }
    if (doc.format > CloudDoc.formatVersion) {
      throw DriveException('Your Drive was saved by a newer version of the app. Update the app on this device.');
    }
    return doc;
  }

  static Uint8List _pack(CloudDoc doc) =>
      Uint8List.fromList(GZipEncoder().encode(utf8.encode(jsonEncode(doc.toJson()))));

  Future<DriveFile> create(String token, CloudDoc doc) async {
    const boundary = 'srishti-papers-part';
    final meta = jsonEncode({
      'name': fileName,
      'parents': ['appDataFolder'],
    });
    final body = BytesBuilder()
      ..add(utf8.encode('--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$meta\r\n'
          '--$boundary\r\nContent-Type: application/octet-stream\r\n\r\n'))
      ..add(_pack(doc))
      ..add(utf8.encode('\r\n--$boundary--'));
    final res = await _send(token, 'POST', '$_upload/files?uploadType=multipart&fields=id,version',
        body: body.toBytes(), type: 'multipart/related; boundary=$boundary');
    return _file(res);
  }

  Future<DriveFile> update(String token, String id, CloudDoc doc) async => _file(await _send(
      token, 'PATCH', '$_upload/files/$id?uploadType=media&fields=id,version',
      body: _pack(doc), type: 'application/octet-stream'));

  Future<void> delete(String token, String id) async {
    try {
      await _send(token, 'DELETE', '$_api/files/$id');
    } on DriveMissingException {
      // Already gone.
    }
  }

  static DriveFile _file(http.Response res) {
    final j = jsonDecode(res.body) as Map;
    return DriveFile(toStr(j['id']), toStr(j['version']));
  }
}
