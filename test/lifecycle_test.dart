import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/api/logger.dart';
import 'package:match_education/l10n/strings.dart';
import 'package:match_education/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

String env(Object? data, {bool ok = true, String ar = ''}) => jsonEncode({
  'message': {'success': ok, 'data': data, 'message_en': '', 'message_ar': ar},
});

http.Response res(String body, int status) =>
    http.Response.bytes(utf8.encode(body), status);

const _session = {
  'user': 'a@b.c',
  'email': 'a@b.c',
  'role': 'student',
  'name': 'طالب',
  'scope': {'student': 'STU-1'},
  'context': {},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('انتهاء الجلسة أثناء الاستخدام', () {
    test('401 يستدعي onSessionExpired مرة واحدة', () async {
      var fired = 0;
      final client = ApiClient(
        baseUrl: 'https://x.test',
        logger: ApiLogger(),
        store: MemoryTokenStore(),
        inner: MockClient(
          (r) async => r.url.path.endsWith('auth.login')
              ? http.Response.bytes(
                  utf8.encode(env(_session)),
                  200,
                  headers: {'set-cookie': 'sid=abc; Path=/'},
                )
              : res(env(null, ok: false, ar: 'انتهت'), 401),
        ),
      )..onSessionExpired = () => fired++;

      final api = Api(client);
      await api.login('a@b.c', 'x');
      // بجلسة قائمة، أي 401 يعني انتهاءها.
      await expectLater(api.summary(), throwsA(isA<ApiError>()));
      expect(fired, 1);
    });

    test('401 بلا جلسة لا يُبلّغ — شاشة الدخول ليست انتهاء جلسة', () async {
      var fired = 0;
      final api = Api(
        ApiClient(
          baseUrl: 'https://x.test',
          logger: ApiLogger(),
          store: MemoryTokenStore(),
          inner: MockClient((_) async => res(env(null, ok: false), 401)),
        )..onSessionExpired = () => fired++,
      );
      await expectLater(api.summary(), throwsA(isA<ApiError>()));
      expect(fired, 0);
    });

    test('handleExpiredSession يمسح الجلسة ويترك رسالة واضحة', () async {
      final api = Api(
        ApiClient(
          baseUrl: 'https://x.test',
          logger: ApiLogger(),
          store: MemoryTokenStore(),
          inner: MockClient(
            (r) async => http.Response.bytes(
              utf8.encode(env(_session)),
              200,
              headers: {'set-cookie': 'sid=abc; Path=/'},
            ),
          ),
        ),
      );
      final app = AppState(api: api);
      await app.signIn('a@b.c', 'x');
      expect(app.signedIn, isTrue);

      await app.handleExpiredSession();
      expect(app.signedIn, isFalse);
      expect(app.signInError, contains('انتهت الجلسة'));
      // الكوكي أُزيل فعلاً، فلا يُعاد استخدام جلسة ميتة.
      expect(api.client.hasSession, isFalse);
    });
  });

  group('دورة حياة أندرويد', () {
    test('الاستئناف بلا جلسة لا يُطلق أي طلب', () async {
      var calls = 0;
      final app = AppState(
        api: Api(
          ApiClient(
            baseUrl: 'https://x.test',
            logger: ApiLogger(),
            store: MemoryTokenStore(),
            inner: MockClient((_) async {
              calls++;
              return res(env(_session), 200);
            }),
          ),
        ),
      );
      app.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(calls, 0);
    });

    test('الحالات غير resumed تُتجاهل', () async {
      var calls = 0;
      final app = AppState(
        api: Api(
          ApiClient(
            baseUrl: 'https://x.test',
            logger: ApiLogger(),
            store: MemoryTokenStore(),
            inner: MockClient((_) async {
              calls++;
              return res(env(_session), 200);
            }),
          ),
        ),
      );
      for (final s in [
        AppLifecycleState.paused,
        AppLifecycleState.inactive,
        AppLifecycleState.detached,
      ]) {
        app.didChangeAppLifecycleState(s);
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(calls, 0);
    });
  });

  group('اللغة', () {
    test('الافتراضي عربي، والتبديل يحفظ ويغيّر الـ locale', () async {
      final app = AppState(
        api: Api(
          ApiClient(
            baseUrl: 'https://x.test',
            logger: ApiLogger(),
            store: MemoryTokenStore(),
            inner: MockClient((_) async => res(env(null), 200)),
          ),
        ),
      );
      expect(app.language, AppLanguage.ar);
      expect(app.locale.languageCode, 'ar');

      await app.setLanguage(AppLanguage.en);
      expect(app.locale.languageCode, 'en');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('match-edu-language'), 'en');
    });

    test('Strings تعطي النص الصحيح لكل لغة', () {
      const ar = Strings(AppLanguage.ar);
      const en = Strings(AppLanguage.en);
      expect(ar.signIn, 'تسجيل الدخول');
      expect(en.signIn, 'Sign in');
      expect(ar.isArabic, isTrue);
      expect(en.isArabic, isFalse);
      // رسائل الخطأ مترجمة أيضاً، فهي أكثر ما يراه المستخدم عند العطل.
      expect(en.errNetwork, contains('server'));
    });
  });
}
