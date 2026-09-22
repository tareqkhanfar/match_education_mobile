// Renders the screens changed in this round at a real phone size, with the
// bundled Cairo font and data captured from test3, and writes each frame to
// PNG for review. Any layout error (overflow, unbounded size) fails the test.
//
//   flutter test test/tour/tour_render_test.dart --dart-define=TOUR_OUT=/some/dir
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/api/logger.dart';
import 'package:match_education/l10n/strings.dart';
import 'package:match_education/models/models.dart';
import 'package:match_education/screens/family_finance_screen.dart';
import 'package:match_education/screens/login_screen.dart';
import 'package:match_education/screens/mail_screen.dart';
import 'package:match_education/screens/settings_screen.dart';
import 'package:match_education/screens/statement_screen.dart';
import 'package:match_education/state/app_state.dart';
import 'package:match_education/state/server_settings.dart';
import 'package:match_education/theme/tokens.dart';
import 'package:match_education/widgets/mail_actions.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = String.fromEnvironment('TOUR_OUT', defaultValue: 'build/tour');

final _live =
    jsonDecode(File('test/tour/statement_live.json').readAsStringSync())
        as Map<String, dynamic>;

String _env(Object? data) => jsonEncode({
  'message': {
    'success': true,
    'data': data,
    'message_en': '',
    'message_ar': '',
  },
});

const _parent = {
  'user': 'ahmad@gmail.com',
  'email': 'ahmad@gmail.com',
  'role': 'parent',
  'name': 'أحمد',
  'scope': {
    'guardian': 'G-1',
    'students': ['EDU-STU-1', 'EDU-STU-2'],
    'children': [
      {'id': 'EDU-STU-1', 'name': 'محمد نادر اسلايمية'},
      {'id': 'EDU-STU-2', 'name': 'انس احمد كراكرة'},
    ],
  },
  'context': {},
};

final _mail = {
  'messages': [
    {
      'id': 'M1',
      'thread': 'M1',
      'sender': 'a',
      'sender_name': 'إدارة المدرسة',
      'sent_on': '2026-09-20 10:00:00',
      'subject': 'اجتماع أولياء الأمور',
      'preview': 'يسعدنا دعوتكم إلى اجتماع أولياء الأمور يوم الخميس…',
      'is_read': false,
      'is_starred': true,
      'is_archived': false,
      'is_deleted': false,
      'outgoing': false,
    },
    {
      'id': 'M2',
      'thread': 'M2',
      'sender': 'b',
      'sender_name': 'أ. خالد المصري',
      'sent_on': '2026-09-18 09:00:00',
      'subject': 'واجب العربي',
      'preview': 'تذكير بموعد تسليم الواجب',
      'is_read': true,
      'is_starred': false,
      'is_archived': false,
      'is_deleted': false,
      'outgoing': false,
    },
  ],
  'folder': 'inbox',
  'folder_label': 'الوارد',
  'total': 2,
};

final _folders = {
  'unread': 1,
  'folders': [
    {'key': 'inbox', 'label': 'الوارد', 'count': 2},
    {'key': 'sent', 'label': 'الصادر', 'count': 1},
    {'key': 'starred', 'label': 'المميّزة', 'count': 1},
    {'key': 'archive', 'label': 'الأرشيف', 'count': 0},
    {'key': 'trash', 'label': 'المحذوفات', 'count': 0},
  ],
};

Api _api() => Api(
  ApiClient(
    baseUrl: 'https://test3.matchprosys.com',
    logger: ApiLogger(),
    store: MemoryTokenStore(),
    inner: MockClient((r) async {
      final path = r.url.path;
      Object? data;
      if (path.endsWith('auth.login') || path.endsWith('auth.me')) {
        data = _parent;
      } else if (path.endsWith('fees.statement')) {
        data = r.url.queryParameters['student'] == null
            ? _live['all']
            : _live['one'];
      } else if (path.endsWith('mail.folders')) {
        data = _folders;
      } else if (path.endsWith('mail.list_messages')) {
        data = _mail;
      } else {
        data = <String, dynamic>{};
      }
      return http.Response.bytes(
        utf8.encode(_env(data)),
        200,
        headers: {'set-cookie': 'sid=tour; Path=/'},
      );
    }),
  ),
);

Future<void> _loadFonts() async {
  final cairo = FontLoader('Cairo')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/Cairo-Variable.ttf').readAsBytesSync(),
        ),
      ),
    );
  await cairo.load();
  // Material icons, so icons render as glyphs rather than boxes.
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

Widget _host(Api api, AppState app, Widget child) => MultiProvider(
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
    locale: const Locale('ar'),
    supportedLocales: Strings.supportedLocales,
    localizationsDelegates: const [
      StringsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: child,
  ),
);

final _boundary = GlobalKey();

Future<void> _shoot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
  final ro =
      _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await ro.toImage(pixelRatio: 2.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_out).createSync(recursive: true);
    File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Widget _framed(Widget child) => RepaintBoundary(key: _boundary, child: child);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(_loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<(Api, AppState)> signedIn() async {
    final api = _api();
    final app = AppState(api: api);
    await app.signIn('ahmad@gmail.com', 'x');
    await app.setActiveChild('EDU-STU-1');
    return (api, app);
  }

  // A phone: 390×844 logical, with a 48px navigation bar at the bottom.
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.viewPadding = const FakeViewPadding(top: 90, bottom: 144);
    tester.view.padding = const FakeViewPadding(top: 90, bottom: 144);
    addTearDown(tester.view.reset);
  }

  testWidgets('login screen: app logo and developer credit', (tester) async {
    phone(tester);
    final api = _api();
    final app = AppState(api: api);
    await tester.pumpWidget(_framed(_host(api, app, const LoginScreen())));
    await tester.pumpAndSettle();
    expect(find.text('00970593081003'), findsOneWidget);
    expect(find.textContaining('ماتش سيستمز'), findsOneWidget);
    await _shoot(tester, '1-login');
  });

  testWidgets('family finance: every child and the family total', (
    tester,
  ) async {
    phone(tester);
    final (api, app) = await signedIn();
    await tester.pumpWidget(
      _framed(
        _host(
          api,
          app,
          Scaffold(
            body: SafeArea(child: FamilyFinanceScreen(onNavigate: (_) {})),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final all = FamilyStatement.fromJson(_live['all'] as Map<String, dynamic>);
    await _shoot(tester, '2-family-finance');
    // Lists build only what is on screen: scroll each child into view.
    for (final c in all.children) {
      await tester.dragUntilVisible(
        find.text(c.studentName),
        find.byType(Scrollable).first,
        const Offset(0, -250),
      );
      expect(find.text(c.studentName), findsOneWidget);
    }
    await tester.pumpAndSettle();
    await _shoot(tester, '2b-family-finance-scrolled');
  });

  testWidgets('statement: ledger, details and every tab', (tester) async {
    phone(tester);
    final (api, app) = await signedIn();
    await tester.pumpWidget(
      _framed(
        _host(
          api,
          app,
          const Scaffold(body: SafeArea(child: StatementScreen())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final one = FamilyStatement.fromJson(_live['one'] as Map<String, dynamic>);
    expect(one.summary!.balance, 3000);
    expect(find.text(moneyExact(3000)), findsWidgets);
    await _shoot(tester, '3a-statement');

    // Open the newest movement (the split payment) and an invoice.
    await tester.tap(find.text('ACC-PAY-2026-00049').first);
    await tester.pumpAndSettle();
    expect(find.text('رصيد دائن غير مخصّص'), findsOneWidget);
    await _shoot(tester, '3b-payment-open');
    await tester.tap(find.text('ACC-PAY-2026-00049').first);
    await tester.pumpAndSettle();

    final inv = find.textContaining('ACC-SINV-2026-00052');
    await tester.dragUntilVisible(
      inv.first,
      find.byType(Scrollable).first,
      const Offset(0, -250),
    );
    await tester.tap(inv.first);
    await tester.pumpAndSettle();
    expect(find.textContaining('إجمالي'), findsWidgets);
    await _shoot(tester, '3c-invoice-open');

    for (final (tab, name) in [
      ('حسب الفصل', '3d-terms'),
      ('الأقساط', '3e-installments'),
      ('الدفعات', '3f-payments'),
    ]) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      await _shoot(tester, name);
    }
  });

  testWidgets('mail: list, hint and the action sheet above the nav bar', (
    tester,
  ) async {
    phone(tester);
    final (api, app) = await signedIn();
    await tester.pumpWidget(
      _framed(
        _host(api, app, const Scaffold(body: SafeArea(child: MailScreen()))),
      ),
    );
    await tester.pumpAndSettle();
    await _shoot(tester, '4-mail');

    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    // The last action must sit above the system navigation bar.
    final trash = find.text('نقل إلى المحذوفات');
    expect(trash, findsOneWidget);
    final bottom = tester.getBottomLeft(trash).dy;
    expect(bottom, lessThan(844 - 48));
    await _shoot(tester, '5-mail-actions');

    // Every action in the sheet is one this message can take.
    final m = MailMessage.fromJson(
      (_mail['messages'] as List).first as Map<String, dynamic>,
    );
    for (final a in mailActionsFor(m, 'inbox')) {
      expect(
        find.text(mailActionLabel(Strings(AppLanguage.ar), a)),
        findsOneWidget,
      );
    }
  });

  testWidgets('settings: about section with the credit', (tester) async {
    phone(tester);
    final (api, app) = await signedIn();
    await tester.pumpWidget(
      _framed(
        _host(
          api,
          app,
          Scaffold(
            body: SafeArea(child: SettingsScreen(onOpen: (_) {})),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('00970593081003'),
      find.byType(Scrollable).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await _shoot(tester, '6-settings-about');
  });
}
