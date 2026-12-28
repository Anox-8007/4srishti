import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:srishti_papers/gemini.dart';
import 'package:srishti_papers/storage.dart';

http.Response _ok() => http.Response('{"candidates":[{"content":{"parts":[{"text":"{\\"ok\\": true}"}]}}]}', 200);

void main() {
  setUp(() => Gemini.retryDelays = const [Duration.zero, Duration.zero, Duration.zero]);

  test('a busy Gemini (503) is tried again until it answers', () async {
    var calls = 0;
    final client = MockClient((_) async => ++calls < 3 ? http.Response('{"error":{"message":"high demand"}}', 503) : _ok());
    await Gemini('key', 'm', client: client).testConnection();
    expect(calls, 3);
  });

  test('a Gemini that stays busy gives a friendly message', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response('{"error":{"message":"high demand"}}', 503);
    });
    await expectLater(
      Gemini('key', 'm', client: client).testConnection(),
      throwsA(isA<GeminiException>().having((e) => e.message, 'message', contains('very busy'))),
    );
    expect(calls, 4);
  });

  test('a wrong key is not retried', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response('{"error":{"message":"API key not valid"}}', 400);
    });
    await expectLater(Gemini('key', 'm', client: client).testConnection(), throwsA(isA<GeminiException>()));
    expect(calls, 1);
  });

  test('the old default model moves to Flash-Lite, a hand-typed model is kept', () async {
    SharedPreferences.setMockInitialValues({});
    final a = AppStore();
    await a.importBackup('{"chapters": [], "model": "gemini-flash-latest"}');
    expect(a.model, 'gemini-3.5-flash-lite');
    await a.importBackup('{"chapters": [], "model": "gemini-3.6-flash"}');
    expect(a.model, 'gemini-3.6-flash');
  });
}
