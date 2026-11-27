import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/models/models.dart';
import 'package:match_education/theme/nav.dart';

Session _session(
  Role role, {
  String? staff,
  bool hidesFinance = false,
  bool rewards = false,
}) => Session.fromJson({
  'user': 'u@x',
  'email': 'u@x',
  'role': role.name,
  'name': 'Test',
  'staffRole': staff,
  'roleLabel': 'X',
  'readOnly': staff == 'supervisor',
  'hidesFinance': hidesFinance,
  'features': {'rewards': rewards},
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
    expect(allowsScreen(nr, AppScreen.attendance), isTrue);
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
      // With every add-on the school can buy, nothing is taken away.
      final s = _session(role, rewards: true);
      expect(tabsFor(s, role).length, tabsByRole[role]!.length);
      // Less only what is a supervisor's or the office's own: follow-up
      // reports read other teachers' work.
      expect(
        menuFor(s, role).expand((g) => g.items).length,
        (menuGroupsByRole[role] ?? const [])
            .expand((g) => g.items)
            .where(
              (e) =>
                  role != Role.teacher ||
                  e.screen != AppScreen.leadershipReports,
            )
            .length,
      );
    }
  });

  test('a paid add-on stays out of the menu until the school has it', () {
    for (final role in Role.values) {
      final off = menuFor(_session(role), role).expand((g) => g.items);
      expect(
        off.where(
          (e) =>
              e.screen == AppScreen.rewards || e.screen == AppScreen.classMode,
        ),
        isEmpty,
        reason: role.name,
      );
    }
  });

  test('a supervisor reads follow-up reports in their own words', () {
    final sup = _session(Role.teacher, staff: 'supervisor');
    expect(allowsScreen(sup, AppScreen.leadershipReports), isTrue);
    expect(allowsScreen(sup, AppScreen.absenceReport), isTrue);
    expect(
      allowsScreen(_session(Role.teacher), AppScreen.leadershipReports),
      isFalse,
    );
    final labels = [
      for (final g in menuFor(sup, Role.teacher)) ...[
        g.title.ar,
        for (final e in g.items) e.label.ar,
      ],
    ];
    for (final mine in ['شعبي', 'طلابي', 'جدولي', 'صفوفي اليوم']) {
      expect(labels, isNot(contains(mine)), reason: mine);
    }
  });
}
