// Shared harness for rendering screens against recorded test3 data.
//
// Reads come from `teacher_live.json` (captured from test3 by the teacher
// account), keyed by method and sorted query. Writes are recorded, not sent,
// so a test can assert the exact payload a screen posts.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/api/logger.dart';
import 'package:match_education/l10n/strings.dart';
import 'package:match_education/state/app_state.dart';
import 'package:match_education/state/server_settings.dart';
import 'package:match_education/theme/tokens.dart';
import 'package:provider/provider.dart';

const tourOut = String.fromEnvironment('TOUR_OUT', defaultValue: 'build/tour');

final Map<String, dynamic> teacherLive =
    jsonDecode(File('test/tour/teacher_live.json').readAsStringSync())
        as Map<String, dynamic>;

String _env(Object? data, {bool ok = true, String ar = '', String en = ''}) =>
    jsonEncode({
      'message': {
        'success': ok,
        'data': data,
        'message_en': en,
        'message_ar': ar,
      },
    });

/// A write the screen sent.
class Posted {
  Posted(this.method, this.body);
  final String method;
  final Map<String, dynamic> body;
  @override
  String toString() => '$method ${jsonEncode(body)}';
}

class FakeServer {
  FakeServer({Map<String, dynamic>? fixtures})
    : fixtures = fixtures ?? teacherLive;

  final Map<String, dynamic> fixtures;
  final List<Posted> posts = [];
  final List<String> misses = [];

  /// Replies for writes, by method. Default: success with a message.
  final Map<String, Object? Function(Map<String, dynamic> body)> onPost = {};

  static String key(String method, Map<String, String> query) {
    if (query.isEmpty) return method;
    final keys = query.keys.toList()..sort();
    return '$method?${keys.map((k) => '$k=${query[k]}').join('&')}';
  }

  Object? read(String method, Map<String, String> query) {
    final exact = key(method, query);
    if (fixtures.containsKey(exact)) return fixtures[exact];
    if (fixtures.containsKey(method)) return fixtures[method];
    // Same method, other parameters: the closest recorded answer.
    for (final k in fixtures.keys) {
      if (k.startsWith('$method?')) return fixtures[k];
    }
    misses.add(exact);
    return <String, dynamic>{};
  }

  Api api() => Api(
    ApiClient(
      baseUrl: 'https://test3.matchprosys.com',
      logger: ApiLogger(),
      store: MemoryTokenStore(),
      inner: MockClient((r) async {
        final method = r.url.pathSegments.last.replaceFirst(
          'match_schools.api.',
          '',
        );
        String body;
        if (r.method == 'POST') {
          final sent = r.body.isEmpty
              ? <String, dynamic>{}
              : jsonDecode(r.body) as Map<String, dynamic>;
          if (method == 'auth.login') {
            body = _env(fixtures['auth.me']);
          } else {
            posts.add(Posted(method, sent));
            final handler = onPost[method];
            body = handler == null
                ? _env({'message_ar': 'تم', 'message_en': 'Done'})
                : _env(handler(sent));
          }
        } else {
          body = _env(read(method, r.url.queryParameters));
        }
        return http.Response.bytes(
          utf8.encode(body),
          200,
          headers: {
            'set-cookie': 'sid=tour; Path=/',
            'content-type': 'application/json',
          },
        );
      }),
    ),
  );
}

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/Cairo-Variable.ttf').readAsBytesSync(),
        ),
      ),
    );
  await cairo.load();
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/home/tareq/flutter';
  final iconFile = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconFile.existsSync()) {
    final icons = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(iconFile.readAsBytesSync())));
    await icons.load();
  }
}

final _boundary = GlobalKey();

Widget host(Api api, AppState app, Widget child, {String locale = 'ar'}) =>
    RepaintBoundary(
      key: _boundary,
      child: MultiProvider(
        providers: [
          Provider<Api>.value(value: api),
          ChangeNotifierProvider<ApiLogger>.value(value: api.client.logger),
          ChangeNotifierProvider<ServerSettings>.value(
            value: ServerSettings(onChanged: (_) {}),
          ),
          ChangeNotifierProvider<AppState>.value(value: app),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.light),
          locale: Locale(locale),
          supportedLocales: Strings.supportedLocales,
          localizationsDelegates: const [
            StringsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: SafeArea(child: child)),
        ),
      ),
    );

Future<void> shoot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  final ro =
      _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await ro.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(tourOut).createSync(recursive: true);
    File('$tourOut/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  tester.view.viewPadding = const FakeViewPadding(top: 90, bottom: 144);
  tester.view.padding = const FakeViewPadding(top: 90, bottom: 144);
  addTearDown(tester.view.reset);
}

/// A signed-in teacher over [server].
Future<(Api, AppState)> teacher(FakeServer server) async {
  final api = server.api();
  final app = AppState(api: api);
  await app.signIn('teacher@match-edu.ps', 'x');
  await app.loadPeriod();
  return (api, app);
}
