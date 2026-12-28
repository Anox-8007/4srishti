import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:srishti_papers/games.dart';
import 'package:srishti_papers/models.dart';
import 'package:srishti_papers/profile.dart';
import 'package:srishti_papers/storage.dart';
import 'package:srishti_papers/sync/cloud_sync.dart';
import 'package:srishti_papers/sync/drive.dart';
import 'package:srishti_papers/sync/google_auth.dart';
import 'package:srishti_papers/sync/merge.dart';

/// Google Drive's app folder, in memory. One per account.
class FakeDrive {
  final files = <String, ({List<int> bytes, int version})>{};
  final requests = <String>[];
  bool offline = false;
  bool full = false;
  String? badToken;
  Future<void> Function()? duringDownload;
  int _n = 0;

  late final client = MockClient((req) async {
    if (offline) throw http.ClientException('No route');
    requests.add('${req.method} ${req.url.path}');
    http.Response json(Object o, [int code = 200]) =>
        http.Response(jsonEncode(o), code, headers: {'content-type': 'application/json; charset=utf-8'});
    if (req.headers['Authorization'] == 'Bearer $badToken') return json({}, 401);
    final id = req.url.pathSegments.last;
    if (req.url.path.endsWith('/about')) {
      return json({
        'user': {'emailAddress': 'amma@example.com', 'displayName': 'Amma'}
      });
    }
    if (req.method == 'GET' && id == 'files') {
      expect(req.url.queryParameters['spaces'], 'appDataFolder');
      return json({
        'files': [for (final e in files.entries) {'id': e.key, 'version': '${e.value.version}'}]
      });
    }
    if (req.method == 'POST') {
      if (full) return _full(json);
      final raw = latin1.decode(req.bodyBytes);
      expect(raw, contains('appDataFolder'));
      final start = raw.indexOf('octet-stream\r\n\r\n') + 'octet-stream\r\n\r\n'.length;
      final newId = 'f${++_n}';
      files[newId] = (bytes: latin1.encode(raw.substring(start, raw.lastIndexOf('\r\n--'))), version: ++_n);
      return json({'id': newId, 'version': '$_n'});
    }
    if (!files.containsKey(id)) return json({}, 404);
    switch (req.method) {
      case 'GET':
        final bytes = files[id]!.bytes;
        await duringDownload?.call();
        return http.Response.bytes(bytes, 200);
      case 'PATCH':
        if (full) return _full(json);
        files[id] = (bytes: req.bodyBytes, version: ++_n);
        return json({'id': id, 'version': '$_n'});
      default:
        files.remove(id);
        return http.Response('', 204);
    }
  });

  static http.Response _full(http.Response Function(Object, [int]) json) => json({
        'error': {
          'errors': [
            {'reason': 'storageQuotaExceeded'}
          ]
        }
      }, 403);

  String get text => utf8.decode(gzip.decode(files.values.single.bytes));
  int get uploads => requests.where((r) => r.startsWith('PATCH') || r.startsWith('POST')).length;
}

class FakeAuth implements DriveAuth {
  FakeAuth(this.device);
  final Device device;
  String email = 'amma@example.com';
  bool allowQuiet = true;
  int _n = 0;

  @override
  Future<void> init() async {}
  @override
  Future<({String token, String email, String name})> signIn() async =>
      (token: 't${++_n}', email: email, name: 'Amma');
  @override
  Future<String?> quietToken(String email) async => allowQuiet ? 't${++_n}' : null;
  @override
  Future<String> askToken(String email) async => 't${++_n}';
  @override
  Future<void> dropToken(String token) async {}
  @override
  Future<void> signOut() async {}
}

/// A phone or browser with its own storage. Only one is "in use" at a time,
/// because the storage plugins are global.
class Device {
  Device(this.drive) : folder = Directory.systemTemp.createTempSync('srishti');
  FakeDrive drive;
  final Directory folder;
  Map<String, Object> disk = {};
  late AppStore store;
  late CloudSync cloud;
  late FakeAuth auth = FakeAuth(this);
  static DateTime now = DateTime(2027, 1, 1, 9);
  static Device? _inUse;

  static Future<void> _leave() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    _inUse?.disk = {for (final k in prefs.getKeys()) k: prefs.get(k)!};
  }

  Future<void> use() async {
    if (_inUse == this) return;
    if (_inUse != null) await _leave();
    _inUse = this;
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({for (final e in disk.entries) e.key: e.value});
  }

  /// Opens the app, or opens it again after closing.
  Future<void> open() async {
    await use();
    store = AppStore();
    await store.load();
    cloud = CloudSync(store, auth: auth, drive: DriveClient(client: drive.client), clock: () => now);
    addTearDown(cloud.dispose);
    await cloud.load();
    await cloud.sync();
  }

  Future<void> signIn({OtherData other = OtherData.cancel}) async {
    await use();
    await cloud.signIn((_) async => other);
  }

  Future<void> sync() async {
    await use();
    later();
    await cloud.sync();
  }

  static void later() => now = now.add(const Duration(minutes: 1));

  Future<Chapter> addChapter(String name, {DateTime? made}) async {
    await use();
    later();
    return store.saveChapter(Chapter(
        id: '$name-${now.microsecondsSinceEpoch}', subject: 'Maths', name: name, text: 'text of $name',
        createdAt: made, updatedAt: made));
  }

  Future<void> play(int stars) async {
    await use();
    later();
    await store.recordGame(chapter: Chapter(id: 'x', subject: 'Maths', name: 'x'), stars: stars);
  }

  List<String> get names => store.chapters.map((c) => c.name).toList()..sort();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeDrive drive;
  late Device phone, web;

  setUp(() {
    Device._inUse = null;
    drive = FakeDrive();
    phone = Device(drive);
    web = Device(drive);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => Device._inUse!.folder.path);
  });

  test('the first sign-in uploads what is on the phone, and the web gets it', () async {
    await phone.open();
    await phone.addChapter('Fractions');
    await phone.play(5);
    await phone.store.updateSettings(gradeTag: 'Grade 5 – CBSE', apiKey: 'SECRET-KEY');
    await phone.signIn();
    expect(phone.cloud.status, SyncStatus.idle);
    expect(drive.text, isNot(contains('SECRET-KEY')));

    await web.open();
    await web.signIn();
    expect(web.names, ['Fractions']);
    expect(web.store.chapters.single.text, 'text of Fractions');
    expect(web.store.progress.stars, 5);
    expect(web.store.gradeTag, 'Grade 5 – CBSE');
    expect(web.store.apiKey, isEmpty);
  });

  test('changes, deletions and stars go both ways', () async {
    await phone.open();
    final fractions = await phone.addChapter('Fractions');
    await phone.addChapter('Angles');
    await phone.signIn();
    await web.open();
    await web.signIn();

    await web.addChapter('Decimals');
    await web.store.deleteChapter(web.store.chapterById(fractions.id)!);
    await web.play(3);
    await web.sync();
    await phone.play(4);
    await phone.sync();
    expect(phone.names, ['Angles', 'Decimals']);
    expect(phone.store.progress.stars, 7);
    expect(phone.store.progress.gamesPlayed, 2);
    await web.sync();
    expect(web.names, ['Angles', 'Decimals']);
    expect(web.store.progress.stars, 7);

    // Nothing left to do: no more uploads.
    final before = drive.uploads;
    await phone.sync();
    await web.sync();
    await phone.sync();
    expect(drive.uploads, before);
  });

  test('stars and chapters earned apart before signing in are added up', () async {
    await phone.open();
    await phone.addChapter('Fractions');
    await phone.play(5);
    await phone.signIn();
    await web.open();
    await web.addChapter('Angles');
    await web.play(3);
    await web.signIn();
    expect(web.names, ['Angles', 'Fractions']);
    expect(web.store.progress.stars, 8);
  });

  test('a device filled from a backup file does not count the stars twice', () async {
    await phone.open();
    await phone.addChapter('Fractions');
    await phone.play(5);
    final backup = phone.store.exportBackup();
    await phone.signIn();
    await web.open();
    await web.store.importBackup(backup);
    await web.play(2);
    await web.signIn();
    expect(web.names, ['Fractions']);
    expect(web.store.progress.stars, 7);
    await phone.sync();
    expect(phone.store.progress.stars, 7);
  });

  test('the later change to the same paper wins on both devices', () async {
    await phone.open();
    await phone.store.addPaper(Paper(id: 'p1', code: 'MAT-0001', subject: 'Maths'));
    await phone.signIn();
    await web.open();
    await web.signIn();
    await phone.use();
    Device.later();
    await phone.store.setPaperStatus(phone.store.papers.single, Status.easy);
    phone.cloud.didChangeAppLifecycleState(AppLifecycleState.paused); // stamps and sends it now
    await phone.cloud.sync();
    await web.use();
    Device.later();
    await web.store.setPaperStatus(web.store.papers.single, Status.review);
    await web.sync();
    await phone.sync();
    expect(web.store.papers.single.status, Status.review);
    expect(phone.store.papers.single.status, Status.review);
  });

  test('works offline and catches up', () async {
    await phone.open();
    await phone.signIn();
    drive.offline = true;
    await phone.addChapter('Fractions');
    await phone.sync();
    expect(phone.cloud.status, SyncStatus.offline);
    expect(phone.cloud.hasUnsavedChanges, isTrue);
    await phone.open(); // closed and opened without internet
    expect(phone.names, ['Fractions']);
    drive.offline = false;
    await phone.sync();
    expect(drive.text, contains('text of Fractions'));
  });

  test('an edit made while downloading is kept', () async {
    await phone.open();
    await phone.addChapter('Fractions');
    await phone.signIn();
    await web.open();
    await web.signIn();
    await phone.addChapter('Angles');
    await phone.sync();
    await web.use();
    drive.duringDownload = () async {
      drive.duringDownload = null;
      await web.addChapter('Decimals');
    };
    await web.sync();
    expect(web.names, ['Angles', 'Decimals', 'Fractions']);
    await phone.sync();
    expect(phone.names, ['Angles', 'Decimals', 'Fractions']);
  });

  test('losing the data on a device never empties Drive', () async {
    await phone.open();
    await phone.addChapter('Fractions');
    await phone.play(5);
    await phone.signIn();
    await phone.sync();
    for (final damage in [null, '{broken']) {
      await Device._leave();
      Device._inUse = null;
      damage == null ? phone.disk.remove('srishti_data_v1') : phone.disk['srishti_data_v1'] = damage;
      await phone.open();
      expect(phone.names, ['Fractions'], reason: '$damage');
      expect(phone.store.progress.stars, 5);
      expect(drive.text, contains('text of Fractions'));
    }
  });

  test('an old browser tab saving over newer data does not delete it from Drive', () async {
    await web.open();
    await web.addChapter('Fractions');
    await web.signIn();
    await web.open();
    final oldTab = AppStore();
    await oldTab.load();
    await web.addChapter('Angles');
    await web.sync();
    await oldTab.recordGame(chapter: oldTab.chapters.single, stars: 1); // saves without Angles
    await web.open();
    expect(web.names, ['Angles', 'Fractions']);
    expect(drive.text, contains('text of Angles'));
  });

  test('a deletion made offline still counts after closing the app', () async {
    await phone.open();
    final c = await phone.addChapter('Fractions');
    await phone.addChapter('Angles');
    await phone.signIn();
    drive.offline = true;
    await phone.store.deleteChapter(phone.store.chapterById(c.id)!);
    Device.later();
    await phone.open();
    await phone.addChapter('Decimals');
    await phone.open();
    drive.offline = false;
    await phone.sync();
    await web.open();
    await web.signIn();
    expect(web.names, ['Angles', 'Decimals']);
  });

  test('two first files made at the same moment are joined into one', () async {
    final other = FakeDrive();
    web.drive = other;
    await phone.open();
    await phone.addChapter('Fractions');
    await phone.signIn();
    await web.open();
    await web.addChapter('Angles');
    await web.signIn();
    drive.files['late'] = other.files.values.single;
    await phone.sync();
    expect(phone.names, ['Angles', 'Fractions']);
    expect(drive.files.length, 1);
    expect(drive.text, allOf(contains('text of Angles'), contains('text of Fractions')));
  });

  test('a token that ran out is replaced, or a tap is asked for', () async {
    await phone.open();
    await phone.signIn();
    drive.badToken = 't1';
    await phone.addChapter('Fractions');
    await phone.sync();
    expect(phone.cloud.status, SyncStatus.idle);
    expect(drive.text, contains('Fractions'));

    drive.badToken = 't2';
    phone.auth.allowQuiet = false; // as on the web
    await phone.addChapter('Angles');
    await phone.sync();
    expect(phone.cloud.status, SyncStatus.needsTap);
    await phone.cloud.reconnect();
    expect(phone.cloud.status, SyncStatus.idle);
    expect(drive.text, contains('Angles'));
  });

  test('a full Drive is explained and nothing is lost', () async {
    await phone.open();
    await phone.addChapter('Fractions');
    drive.full = true;
    await phone.signIn();
    expect(phone.cloud.status, SyncStatus.error);
    expect(phone.cloud.message, contains('storage is full'));
    expect(phone.names, ['Fractions']);
    drive.full = false;
    await phone.sync();
    expect(drive.text, contains('Fractions'));
  });

  test('a damaged or newer file in Drive is left alone', () async {
    await phone.open();
    await phone.addChapter('Fractions');
    final newer = gzip.encode(utf8.encode(jsonEncode({'app': 'srishti-papers', 'format': 2})));
    for (final bytes in [utf8.encode('junk'), newer]) {
      drive.files['f'] = (bytes: bytes, version: 1);
      phone.cloud.signedIn ? await phone.sync() : await phone.signIn();
      expect(phone.cloud.status, SyncStatus.error);
      expect(drive.files['f']!.bytes, bytes);
      expect(phone.names, ['Fractions']);
    }
  });

  test('signing out can clear a shared device without touching Drive', () async {
    await web.open();
    await web.addChapter('Fractions');
    await web.store.updateSettings(apiKey: 'SECRET-KEY');
    await web.signIn();
    await web.cloud.signOut(removeData: true);
    expect(web.store.hasData, isFalse);
    await web.open();
    expect(web.store.hasData, isFalse);
    expect(web.store.apiKey, isEmpty);
    expect(web.cloud.signedIn, isFalse);
    expect(drive.text, contains('text of Fractions'));
    await web.signIn();
    expect(web.names, ['Fractions']);
  });

  test('another family on the same device does not get the first one\'s data unless asked', () async {
    await web.open();
    await web.addChapter('Fractions');
    await web.play(5);
    await web.signIn();
    await web.cloud.signOut(removeData: false);
    expect(web.names, ['Fractions']);

    final theirs = FakeDrive();
    web.drive = theirs;
    await web.open();
    web.auth.email = 'friend@example.com';
    await web.signIn(); // cancelled
    expect(web.cloud.signedIn, isFalse);
    expect(theirs.files, isEmpty);
    await web.signIn(other: OtherData.replace);
    expect(web.cloud.email, 'friend@example.com');
    expect(web.store.hasData, isFalse);
    expect(theirs.text, isNot(contains('Fractions')));
    expect(drive.text, contains('Fractions'));
  });

  test('continuing without signing in is remembered', () async {
    await phone.open();
    expect(phone.cloud.skipped, isFalse);
    await phone.cloud.skip();
    await phone.open();
    expect(phone.cloud.skipped, isTrue);
    expect(drive.requests, isEmpty);
  });

  group('the Gemini key', () {
    test('moves out of the backed-up data into its own file', () async {
      phone.disk = {
        'srishti_data_v1': jsonEncode({'version': 1, 'apiKey': 'SECRET-KEY', 'chapters': []})
      };
      await phone.open();
      expect(phone.store.apiKey, 'SECRET-KEY');
      await Device._leave();
      expect(jsonEncode(phone.disk), isNot(contains('SECRET-KEY')));
      expect(File('${phone.folder.path}/private/gemini_key.txt').readAsStringSync(), 'SECRET-KEY');
      await phone.open();
      expect(phone.store.apiKey, 'SECRET-KEY');
    });

    test('stays with the data where there is no private folder, as on the web', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null);
      await web.open();
      await web.store.updateSettings(apiKey: 'SECRET-KEY');
      await web.open();
      expect(web.store.apiKey, 'SECRET-KEY');
      expect(web.store.exportBackup(), isNot(contains('SECRET-KEY')));
    });
  });

  test('fields a newer app version added survive a sync', () async {
    final data = Chapter(id: 'c1', subject: 'Maths', name: 'Fractions').toJson()..['newField'] = 'keep me';
    final doc = CloudDoc(items: {
      'chapter:c1': {'at': 5, 'data': data},
      'avatar:1': {'at': 5, 'data': {'colour': 'blue'}},
    });
    drive.files['f'] = (bytes: gzip.encode(utf8.encode(jsonEncode(doc.toJson()))), version: 1);
    await phone.open();
    await phone.signIn();
    await phone.addChapter('Angles');
    await phone.sync();
    await phone.sync();
    expect(drive.text, allOf(contains('keep me'), contains('avatar:1'), contains('text of Angles')));
    expect(drive.text, isNot(contains('"del"')));
  });

  group('the child\'s details', () {
    const asha = ChildProfile(name: 'Asha', avatar: 'owl', school: 'Lakeside', setupDone: true);

    test('reach the other device, and later changes go both ways', () async {
      await phone.open();
      await phone.store.updateSettings(profile: asha);
      await phone.signIn();
      await web.open();
      await web.signIn();
      expect(web.store.profile.toJson(), asha.toJson());
      await web.use();
      await web.store.updateSettings(profile: web.store.profile.copyWith(avatar: 'cat'));
      await web.sync();
      await phone.sync();
      expect(phone.store.profile.avatar, 'cat');
      expect(phone.store.profile.school, 'Lakeside');
    });

    test('given first win over a second device that asked before it had synced', () async {
      await phone.open();
      await phone.signIn();
      await web.open();
      await web.signIn(); // both signed in with the version before this
      await phone.use();
      await phone.store.updateSettings(profile: asha);
      await phone.sync();
      await web.use();
      await web.store.updateSettings(profile: const ChildProfile(name: 'Asha', setupDone: true));
      await web.sync();
      await phone.sync();
      expect(web.store.profile.school, 'Lakeside');
      expect(phone.store.profile.school, 'Lakeside');
    });

    test('do not go to another account on the same device', () async {
      await web.open();
      await web.store.updateSettings(profile: asha);
      await web.signIn();
      await web.cloud.signOut(removeData: false);
      final theirs = FakeDrive();
      web.drive = theirs;
      await web.open();
      web.auth.email = 'friend@example.com';
      await web.signIn();
      expect(web.store.profile.setupDone, isFalse);
      expect(theirs.text, isNot(contains('Asha')));
    });

    test('come back when another device\'s older version dropped them', () async {
      await phone.open();
      await phone.store.updateSettings(profile: asha);
      await phone.signIn();
      final id = drive.files.keys.single;
      final doc = jsonDecode(drive.text) as Map<String, dynamic>;
      (doc['items'] as Map)['profile'] = {'at': Device.now.millisecondsSinceEpoch + 5000, 'del': true};
      drive.files[id] = (bytes: gzip.encode(utf8.encode(jsonEncode(doc))), version: 99);
      await phone.sync();
      await phone.sync();
      expect(phone.store.profile.name, 'Asha');
      expect(drive.text, contains('Lakeside'));
    });
  });

  test('every kind of item comes back the same', () async {
    await phone.open();
    final c = await phone.addChapter('Fractions');
    await phone.store.saveTemplate(StyleTemplate(id: 't1', name: 'Unit test', subject: 'Maths', sections: [
      TemplateSection(heading: 'A', type: 'mcq', count: 2, marksEach: 1),
    ]));
    await phone.store.addPaper(Paper(id: 'p1', code: 'MAT-0001', subject: 'Maths', title: 'हिंदी'));
    await phone.store.saveGamePack(GamePack(
      chapterId: c.id,
      quiz: [for (var i = 0; i < 3; i++) QuizItem(question: 'q$i', options: const ['a', 'b'], answer: 0)],
      cards: [for (var i = 0; i < 3; i++) FlashCard('f$i', 'b$i')],
      pairs: [for (var i = 0; i < 3; i++) MatchPair('l$i', 'r$i')],
      truths: [for (var i = 0; i < 3; i++) TrueFalse('s$i', true)],
    ));
    await phone.store.updateSettings(profile: const ChildProfile(name: 'Asha', setupDone: true));
    await phone.signIn();
    await web.open();
    await web.signIn();
    expect(web.store.syncItems(), phone.store.syncItems());
    expect(web.store.syncItems().length, 6);
  });
}
