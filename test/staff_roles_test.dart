import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/models/models.dart';
import 'package:match_education/theme/nav.dart';

Session _session(Role role, {String? staff, bool hidesFinance = false}) =>
    Session.fromJson({
      'user': 'u@x',
      'email': 'u@x',
      'role': role.name,
      'name': 'Test',
      'staffRole': staff,
      'roleLabel': 'X',
      'readOnly': staff == 'supervisor',
      'hidesFinance': hidesFinance,
    });

void main() {
  test('session reads the staff role', () {
    final s = _session(Role.teacher, staff: 'supervisor', hidesFinance: true);
    expect(s.staffRole, StaffRole.supervisor);
    expect(s.readOnly, isTrue);
    expect(s.hidesFinance, isTrue);
    expect(_session(Role.admin).staffRole, isNull);
  });

  test('vice principal: everything but finance', () {
    final vp = _session(
      Role.admin,
      staff: 'vice_principal',
      hidesFinance: true,
    );
    expect(allowsScreen(vp, AppScreen.fees), isFalse);
    expect(allowsScreen(vp, AppScreen.reports), isTrue);
    expect(allowsScreen(vp, AppScreen.secretaries), isTrue);
    final open = _session(Role.admin, staff: 'vice_principal');
    expect(allowsScreen(open, AppScreen.fees), isTrue);
  });

  test('supervisor: academic screens only', () {
    final sv = _session(Role.teacher, staff: 'supervisor', hidesFinance: true);
    expect(allowsScreen(sv, AppScreen.attendance), isTrue);
    expect(allowsScreen(sv, AppScreen.grades), isTrue);
    expect(allowsScreen(sv, AppScreen.wellbeing), isFalse);
    expect(allowsScreen(sv, AppScreen.specialistForms), isFalse);
    final menu = menuFor(
      sv,
      Role.teacher,
    ).expand((g) => g.items).map((e) => e.screen);
    expect(menu, isNot(contains(AppScreen.wellbeing)));
    expect(menu, isNot(contains(AppScreen.printRequests)));
    expect(menu, contains(AppScreen.schedule));
  });

  test('nurse: health and nursing forms, own tabs', () {
    final nr = _session(Role.secretary, staff: 'nurse', hidesFinance: true);
    expect(allowsScreen(nr, AppScreen.specialistForms), isTrue);
    expect(allowsScreen(nr, AppScreen.fees), isFalse);
    expect(allowsScreen(nr, AppScreen.attendance), isFalse);
    final tabs = tabsFor(nr, Role.secretary).map((t) => t.screen).toList();
    expect(tabs, isNot(contains(AppScreen.fees)));
    expect(tabs, contains(AppScreen.specialistForms));
    for (final g in menuFor(nr, Role.secretary)) {
      for (final e in g.items) {
        if (e.screen != null) expect(allowsScreen(nr, e.screen!), isTrue);
      }
    }
  });

  test('ordinary roles are untouched', () {
    for (final role in Role.values) {
      final s = _session(role);
      expect(tabsFor(s, role).length, tabsByRole[role]!.length);
      expect(
        menuFor(s, role).expand((g) => g.items).length,
        (menuGroupsByRole[role] ?? const []).expand((g) => g.items).length,
      );
    }
  });
}
