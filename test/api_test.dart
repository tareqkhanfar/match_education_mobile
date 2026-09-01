import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/api/logger.dart';
import 'package:match_education/state/server_settings.dart';

/// Frappe wraps every whitelisted return value in `message`, and the app's own
/// envelope sits inside that.
String envelope(
  Object? data, {
  bool success = true,
  String ar = '',
  String en = '',
}) => jsonEncode({
  'message': {
    'success': success,
    'data': data,
    'message_en': en,
    'message_ar': ar,
  },
});

/// `http.Response(String, …)` encodes its body as Latin-1, which cannot carry
/// Arabic. The real server sends UTF-8, so the fakes must too.
http.Response json(String body, int status, {Map<String, String>? headers}) =>
    http.Response.bytes(
      utf8.encode(body),
      status,
      headers: headers ?? const {},
    );

void main() {
  group('ServerSettings.normalise', () {
    test('adds https to a bare public host', () {
      expect(
        ServerSettings.normalise('school.example.com'),
        'https://school.example.com',
      );
    });

    test('uses http for local addresses, which are not served over TLS', () {
      expect(
        ServerSettings.normalise('localhost:8000'),
        'http://localhost:8000',
      );
      expect(ServerSettings.normalise('10.0.2.2:8000'), 'http://10.0.2.2:8000');
      expect(ServerSettings.normalise('192.168.1.50'), 'http://192.168.1.50');
    });

    test('keeps an explicit scheme', () {
      expect(
        ServerSettings.normalise('http://school.test'),
        'http://school.test',
      );
    });

    test('trims whitespace and trailing slashes', () {
      expect(
        ServerSettings.normalise('  https://a.test///  '),
        'https://a.test',
      );
    });
  });

  group('ServerSettings.validate', () {
    test('rejects an empty address', () {
      expect(ServerSettings.validate('   '), isNotNull);
    });

    test('accepts a plain host', () {
      expect(ServerSettings.validate('school.example.com'), isNull);
    });
  });

  group('ApiClient', () {
    late ApiLogger logger;

    setUp(() => logger = ApiLogger());

    ApiClient clientWith(MockClient mock) => ApiClient(
      baseUrl: 'https://school.test',
      logger: logger,
      inner: mock,
      store: MemoryTokenStore(),
    );

    test('unwraps the Frappe envelope and logs the round trip', () async {
      final api = Api(
        clientWith(
          MockClient((request) async {
            expect(
              request.url.path,
              '/api/method/match_schools.api.dashboard.summary',
            );
            return json(
              envelope({
                'kpi': {'students': 5},
              }),
              200,
            );
          }),
        ),
      );

      final data = await api.summary();
      expect((data['kpi'] as Map)['students'], 5);

      expect(logger.length, 1);
      final entry = logger.entries.single;
      expect(entry.method, 'dashboard.summary');
      expect(entry.status, 200);
      expect(entry.ok, isTrue);
      // The response JSON is kept for the log screen to show.
      expect(entry.responseJson, contains('students'));
    });

    test(
      'turns success:false into an ApiError carrying the Arabic message',
      () async {
        final api = Api(
          clientWith(
            MockClient(
              (_) async => json(
                envelope(null, success: false, en: 'Nope', ar: 'غير مسموح'),
                200,
              ),
            ),
          ),
        );

        await expectLater(
          api.summary(),
          throwsA(
            isA<ApiError>()
                .having((e) => e.display, 'display', 'غير مسموح')
                .having((e) => e.message, 'message', 'Nope'),
          ),
        );
      },
    );

    test('reports an HTTP failure and flags it in the log', () async {
      final api = Api(
        clientWith(
          MockClient(
            (_) async => json(
              envelope(
                null,
                success: false,
                en: 'Bad creds',
                ar: 'بيانات خاطئة',
              ),
              401,
            ),
          ),
        ),
      );

      await expectLater(
        api.login('a@b.c', 'wrong'),
        throwsA(
          isA<ApiError>().having(
            (e) => e.isUnauthorised,
            'isUnauthorised',
            true,
          ),
        ),
      );
      expect(logger.entries.single.ok, isFalse);
    });

    test('never writes the password into the log', () async {
      final api = Api(
        clientWith(
          MockClient(
            (_) async => json(envelope({'user': 'x', 'scope': null}), 200),
          ),
        ),
      );

      await api.login('noor@match.edu', 'super-secret');
      final request = logger.entries.single.requestJson;
      expect(request, contains('noor@match.edu'));
      expect(request, isNot(contains('super-secret')));
    });

    test('never writes the session cookie into the log', () async {
      final client = clientWith(
        MockClient(
          (_) async => json(
            envelope({'user': 'x', 'scope': null}),
            200,
            headers: {'set-cookie': 'sid=abc123; Path=/'},
          ),
        ),
      );
      final api = Api(client);

      await api.me();
      await api.me(); // second call now carries the captured cookie
      final headers = logger.entries.first.requestHeaders ?? const {};
      expect(headers['Cookie'], isNot(contains('abc123')));
    });

    test('يحوّل أعطال الشبكة إلى رسالة عربية بدل نصّ تقني', () async {
      final api = Api(
        clientWith(
          MockClient((_) async {
            throw http.ClientException('connection refused');
          }),
        ),
      );

      // المستخدم يجب ألا يرى "ClientException" على الشاشة.
      await expectLater(
        api.summary(),
        throwsA(
          isA<ApiError>()
              .having((e) => e.kind, 'kind', ApiFailure.network)
              .having((e) => e.canRetry, 'canRetry', isTrue)
              .having((e) => e.display, 'display', contains('تعذّر الاتصال')),
        ),
      );
      // السجل يحتفظ بالنصّ التقني للتشخيص.
      final entry = logger.entries.single;
      expect(entry.error, contains('connection refused'));
      expect(entry.ok, isFalse);
    });

    test('انتهاء الجلسة يُصنَّف auth ولا يُقترح إعادة المحاولة', () async {
      final api = Api(
        clientWith(
          MockClient(
            (_) async => json(
              envelope(
                null,
                success: false,
                en: 'Not signed in',
                ar: 'لم يتم تسجيل الدخول.',
              ),
              401,
            ),
          ),
        ),
      );

      try {
        await api.summary();
        fail('expected ApiError');
      } on ApiError catch (e) {
        expect(e.kind, ApiFailure.auth);
        expect(e.isUnauthorised, isTrue);
        // إعادة المحاولة على جلسة منتهية لا تفيد المستخدم.
        expect(e.canRetry, isFalse);
        expect(e.display, 'لم يتم تسجيل الدخول.');
      }
    });

    test('خطأ الخادم 500 يُصنَّف server ويقبل إعادة المحاولة', () async {
      final api = Api(
        clientWith(
          MockClient(
            (_) async => json(envelope(null, success: false, en: 'boom'), 500),
          ),
        ),
      );

      try {
        await api.summary();
        fail('expected ApiError');
      } on ApiError catch (e) {
        expect(e.kind, ApiFailure.server);
        expect(e.canRetry, isTrue);
        expect(e.display, contains('خطأ في الخادم'));
      }
    });

    test('follows the base URL when the user changes servers', () async {
      final seen = <String>[];
      final client = clientWith(
        MockClient((request) async {
          seen.add(request.url.origin);
          return json(envelope(const {}), 200);
        }),
      );
      final api = Api(client);

      await api.summary();
      client.baseUrl = 'https://other.test';
      await api.summary();

      expect(seen, ['https://school.test', 'https://other.test']);
    });

    test('caps the log so a long session cannot grow without bound', () async {
      final small = ApiLogger(capacity: 3);
      final api = Api(
        ApiClient(
          baseUrl: 'https://school.test',
          logger: small,
          inner: MockClient((_) async => json(envelope(const {}), 200)),
          store: MemoryTokenStore(),
        ),
      );

      for (var i = 0; i < 5; i++) {
        await api.summary();
      }
      expect(small.length, 3);
    });
  });

  group('ApiLogEntry.pretty', () {
    test('indents a JSON string', () {
      expect(ApiLogEntry.pretty('{"a":1}'), '{\n  "a": 1\n}');
    });

    test('passes non-JSON text through untouched', () {
      expect(ApiLogEntry.pretty('<html>500</html>'), '<html>500</html>');
    });

    test('shows a dash for nothing at all', () {
      expect(ApiLogEntry.pretty(null), '—');
    });
  });
}
