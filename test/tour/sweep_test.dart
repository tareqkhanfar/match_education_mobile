// Every screen a role's menu offers, opened on that role's real data: no
// exception, and every read answered by a recorded fixture. A miss means a
// screen asks the server for something the fixtures never captured — capture
// it, then read the screenshot.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/shell.dart';
import 'package:match_education/theme/nav.dart';
import 'package:match_education/models/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

const _skip = {AppScreen.home, AppScreen.menu, AppScreen.settings};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  for (final role in [Role.teacher, Role.admin, Role.student, Role.parent]) {
    final screens = <AppScreen>{
      for (final t in tabsByRole[role]!) t.screen,
      for (final g in menuGroupsByRole[role]!)
        for (final e in g.items) ?e.screen,
    }.difference(_skip);
    for (final screen in screens) {
      testWidgets('${role.name}: ${screen.name}', (tester) async {
        phone(tester);
        final server = FakeServer(
          fixtures: switch (role) {
            Role.admin || Role.secretary => adminLive,
            Role.student => studentLive,
            Role.parent => parentLive,
            Role.teacher => teacherLive,
          },
        );
        final (api, app) = switch (role) {
          Role.admin || Role.secretary => await admin(server),
          Role.teacher => await teacher(server),
          _ => await family(server),
        };
        // Only what this account's menu actually offers (a plain teacher
        // has no follow-up reports — those are a supervisor's).
        if (!allowsScreen(app.session, screen)) return;
        await tester.pumpWidget(
          host(api, app, Scaffold(body: buildAppScreen(screen, role, (_) {}))),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        await shoot(tester, 'sweep-${role.name}-${screen.name}');
        expect(tester.takeException(), isNull);
        expect(server.misses, isEmpty, reason: server.misses.join('\n'));
      });
    }
  }
}
