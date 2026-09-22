import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/api/logger.dart';
import 'package:match_education/l10n/strings.dart';
import 'package:match_education/state/app_state.dart';
import 'package:match_education/state/saved_credentials.dart';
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

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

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

    test('رفضٌ والجلسة سليمة (صلاحية لا انتهاء) لا يُخرج المستخدم', () async {
      // 403 تعني أيضاً «هذا الدور لا يرى هذه الشاشة». الخادم هنا ما زال يقبل
      // الجلسة، فلا يجوز أن ينتهي الأمر بشاشة الدخول.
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
      expect(app.signedIn, isTrue);
      expect(api.client.hasSession, isTrue);
    });

    test('جلسة منتهية بلا كلمة محفوظة: خروج برسالة واضحة', () async {
      var expired = false;
      final api = Api(
        ApiClient(
          baseUrl: 'https://x.test',
          logger: ApiLogger(),
          store: MemoryTokenStore(),
          inner: MockClient((r) async {
            if (r.url.path.endsWith('auth.login') && !expired) {
              return http.Response.bytes(
                utf8.encode(env(_session)),
                200,
                headers: {'set-cookie': 'sid=abc; Path=/'},
              );
            }
            return expired
                ? res(env(null, ok: false), 403)
                : res(env(_session), 200);
          }),
        ),
      );
      final app = AppState(api: api);
      await app.signIn('a@b.c', 'x');
      expired = true;

      await app.handleExpiredSession();
      expect(app.signedIn, isFalse);
      expect(app.signInError, contains('انتهت الجلسة'));
      // الكوكي أُزيل فعلاً، فلا يُعاد استخدام جلسة ميتة.
      expect(api.client.hasSession, isFalse);
    });

    test(
      'جلسة منتهية مع «تذكّر كلمة المرور»: دخول صامت ويبقى داخل التطبيق',
      () async {
        var expired = false;
        var logins = 0;
        final api = Api(
          ApiClient(
            baseUrl: 'https://x.test',
            logger: ApiLogger(),
            store: MemoryTokenStore(),
            inner: MockClient((r) async {
              if (r.url.path.endsWith('auth.login')) {
                logins++;
                expired = false; // دخول جديد = جلسة جديدة
                return http.Response.bytes(
                  utf8.encode(env(_session)),
                  200,
                  headers: {'set-cookie': 'sid=new$logins; Path=/'},
                );
              }
              return expired
                  ? res(env(null, ok: false), 403)
                  : res(env(_session), 200);
            }),
          ),
        );
        final app = AppState(api: api);
        await app.signIn('a@b.c', 'secret');
        await SavedCredentials.save('a@b.c', 'secret');
        expired = true;

        await app.handleExpiredSession();
        expect(app.signedIn, isTrue);
        expect(logins, 2);
        expect(api.client.hasSession, isTrue);
      },
    );

    test('رفوض كثيرة معاً تُعالَج مرة واحدة', () async {
      var meCalls = 0;
      final api = Api(
        ApiClient(
          baseUrl: 'https://x.test',
          logger: ApiLogger(),
          store: MemoryTokenStore(),
          inner: MockClient((r) async {
            if (r.url.path.endsWith('auth.me')) meCalls++;
            return http.Response.bytes(
              utf8.encode(env(_session)),
              200,
              headers: {'set-cookie': 'sid=abc; Path=/'},
            );
          }),
        ),
      );
      final app = AppState(api: api);
      await app.signIn('a@b.c', 'x');
      await Future.wait([
        app.handleExpiredSession(),
        app.handleExpiredSession(),
        app.handleExpiredSession(),
      ]);
      expect(meCalls, 1);
      expect(app.signedIn, isTrue);
    });
  });

  group('فتح التطبيق', () {
    test(
      'بلا اتصال بالخادم: يفتح على آخر حساب معروف لا على شاشة الدخول',
      () async {
        var online = true;
        final store = MemoryTokenStore();
        Api build() => Api(
          ApiClient(
            baseUrl: 'https://x.test',
            logger: ApiLogger(),
            store: store,
            inner: MockClient((r) async {
              if (!online) throw const SocketException('offline');
              return http.Response.bytes(
                utf8.encode(env(_session)),
                200,
                headers: {'set-cookie': 'sid=abc; Path=/'},
              );
            }),
          ),
        );

        // التشغيل الأول: دخول عادي يحفظ الجلسة.
        final first = AppState(api: build());
        await first.signIn('a@b.c', 'x');

        // التشغيل الثاني بلا شبكة.
        online = false;
        final second = AppState(api: build());
        await second.bootstrap();
        expect(second.signedIn, isTrue);
        expect(second.role.name, 'student');
      },
    );

    test('بعد «تسجيل الخروج» المقصود لا يُدخله تلقائياً', () async {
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
      await app.signIn('a@b.c', 'secret');
      await SavedCredentials.save('a@b.c', 'secret');
      await app.signOut();

      final next = AppState(api: api);
      await next.bootstrap();
      expect(next.signedIn, isFalse);
      // الكلمة ما زالت محفوظة لتعبئة الحقول.
      expect(await SavedCredentials.read(), isNotNull);
    });

    test('جلسة منتهية عند الفتح مع «تذكّر كلمة المرور»: يدخل مباشرة', () async {
      final store = MemoryTokenStore();
      await store.write('dead-sid');
      var logins = 0;
      final api = Api(
        ApiClient(
          baseUrl: 'https://x.test',
          logger: ApiLogger(),
          store: store,
          inner: MockClient((r) async {
            if (r.url.path.endsWith('auth.login')) {
              logins++;
              return http.Response.bytes(
                utf8.encode(env(_session)),
                200,
                headers: {'set-cookie': 'sid=fresh; Path=/'},
              );
            }
            final cookie = r.headers['Cookie'] ?? '';
            return cookie.contains('fresh')
                ? res(env(_session), 200)
                : res(env(null, ok: false), 403);
          }),
        ),
      );
      await SavedCredentials.save('a@b.c', 'secret');
      final app = AppState(api: api);
      await app.bootstrap();
      expect(app.signedIn, isTrue);
      expect(logins, 1);
    });

    test('كلمة محفوظة رفضها الخادم تُمسح ولا يُعاد تجريبها', () async {
      final api = Api(
        ApiClient(
          baseUrl: 'https://x.test',
          logger: ApiLogger(),
          store: MemoryTokenStore(),
          inner: MockClient((_) async => res(env(null, ok: false), 401)),
        ),
      );
      await SavedCredentials.save('a@b.c', 'old-password');
      final app = AppState(api: api);
      await app.bootstrap();
      expect(app.signedIn, isFalse);
      expect(await SavedCredentials.read(), isNull);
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
