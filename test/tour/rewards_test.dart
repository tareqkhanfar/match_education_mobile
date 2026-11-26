// التحفيز: the pupil's character matches the web's, real answers parse, the
// classroom flow sends the right tap, a pupil and a guardian read their year,
// and the screens stay out of the menu until the school has the add-on.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/api/rewards_api.dart';
import 'package:match_education/models/models.dart';
import 'package:match_education/screens/class_mode_screen.dart';
import 'package:match_education/screens/rewards_screen.dart';
import 'package:match_education/theme/nav.dart';
import 'package:match_education/widgets/reward_avatar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('character', () {
    test('same default character as the web for the same pupil', () {
      // Expected values computed with the web's hash (reward-avatar.tsx).
      const web = {
        'EDU-STU-2026-00002': (2, 4, 1, 1),
        'EDU-STU-2026-00003': (5, 2, 5, 4),
        'طالب': (7, 2, 0, 0),
        'x': (7, 4, 2, 0),
      };
      web.forEach((seed, v) {
        final a = defaultAvatar(seed);
        expect((a.body, a.eyes, a.mouth, a.bg), v, reason: seed);
        expect(a.acc, 'none');
      });
    });

    test('path data draws where the web draws it', () {
      final body = svgPath(
        'M19 62 C19 38 33 27 50 27 C67 27 81 38 81 62 C81 81 67 91 50 91 C33 91 19 81 19 62 Z',
      ).getBounds();
      expect(body.left, closeTo(19, 0.01));
      expect(body.right, closeTo(81, 0.01));
      expect(body.top, closeTo(27, 0.5));
      expect(body.bottom, closeTo(91, 0.5));
      final strokes = svgPath('M33 82 H39 M45 85 H51').getBounds();
      expect(strokes.left, 33);
      expect(strokes.right, 51);
    });

    testWidgets('every part and accessory paints', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Wrap(
            children: [
              for (var i = 0; i < 8; i++)
                RewardAvatar(
                  seed: '$i',
                  size: 40,
                  spec: AvatarSpec(
                    body: i,
                    eyes: i % 6,
                    mouth: (i + 3) % 6,
                    bg: i % 6,
                    acc: const [
                      'cap',
                      'bow',
                      'glasses',
                      'headphones',
                      'flower',
                      'star',
                      'scarf',
                      'graduation',
                    ][i],
                  ),
                ),
              for (final acc in ['halo', 'crown', 'laurel', 'none'])
                RewardAvatar(
                  seed: acc,
                  size: 40,
                  spec: AvatarSpec(body: 1, eyes: 5, mouth: 4, bg: 2, acc: acc),
                ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  test('Arabic counts agree with the number', () {
    expect(countAr(1, 'day'), 'يوم واحد');
    expect(countAr(2, 'student'), 'طالبان');
    expect(countAr(9, 'day'), '9 أيام');
    expect(countAr(14, 'day'), '14 يوماً');
    expect(countAr(100, 'point'), '100 نقطة');
    expect(countAr(103, 'badge'), '103 أوسمة');
  });

  group('real answers parse', () {
    test('teacher board', () {
      final b = ClassBoard.fromJson(
        Map<String, dynamic>.from(teacherLive['rewards.board'] as Map),
      );
      expect(b.sections, isNotEmpty);
      expect(b.students, isNotEmpty);
      expect(b.skills.length, greaterThanOrEqualTo(8));
      expect(b.groupId, isNotNull);
      expect(b.cap, greaterThan(0));
    });

    test('pupil progress', () {
      final p = RewardProgress.fromJson(
        Map<String, dynamic>.from(studentLive['rewards.progress'] as Map),
      );
      expect(p.levels.length, 10);
      expect(p.badges.length, 15);
      for (final f in p.badges) {
        expect(f.tiers.length, 3, reason: f.family);
      }
      expect(p.accessories.length, 12);
      expect(p.level.level, greaterThanOrEqualTo(1));
    });

    test('section cup', () {
      final c = RewardCup.fromJson(
        Map<String, dynamic>.from(
          teacherLive['rewards.cup?period=week'] as Map,
        ),
      );
      expect(c.sections, isNotEmpty);
      expect(c.sections.first.rank, 1);
      expect(c.sections.any((s) => s.mine), isTrue);
    });
  });

  group('menus', () {
    Session session(bool on) => Session.fromJson({
      ...Map<String, dynamic>.from(teacherLive['auth.me'] as Map),
      'features': {'rewards': on},
    });

    test('hidden until the school has the add-on', () {
      expect(allowsScreen(session(false), AppScreen.classMode), isFalse);
      expect(allowsScreen(session(false), AppScreen.rewards), isFalse);
      expect(allowsScreen(session(true), AppScreen.classMode), isTrue);
      final entries = [
        for (final g in menuFor(session(false), Role.teacher)) ...g.items,
      ];
      expect(entries.any((e) => e.screen == AppScreen.classMode), isFalse);
    });

    test('supervisors and nurses never see them', () {
      for (final staff in ['supervisor', 'nurse']) {
        final s = Session.fromJson({
          ...Map<String, dynamic>.from(teacherLive['auth.me'] as Map),
          'staffRole': staff,
          'features': {'rewards': true},
        });
        expect(allowsScreen(s, AppScreen.classMode), isFalse, reason: staff);
        expect(allowsScreen(s, AppScreen.rewards), isFalse, reason: staff);
      }
    });
  });

  for (final lang in ['ar', 'en']) {
    final ar = lang == 'ar';

    testWidgets('classroom: tap a pupil, pick a skill, undo ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final board = ClassBoard.fromJson(
        Map<String, dynamic>.from(teacherLive['rewards.board'] as Map),
      );
      final pupil = board.students.first;
      final skill = board.skills.first;
      server.onPost['rewards.award'] = (body) => {
        'awarded': [
          {
            'entry': 'MS-RWD-T-1',
            'student': pupil.id,
            'points': skill.points,
            'year': pupil.year + skill.points,
            'level': pupil.level,
          },
        ],
        'skipped': [],
      };
      server.onPost['rewards.undo'] = (body) => {'removed': 1};
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: ClassModeScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'rw-1-board-$lang');
      expect(find.text(pupil.firstName), findsWidgets);

      await tester.tap(find.text(pupil.firstName).first);
      await tester.pumpAndSettle();
      await shoot(tester, 'rw-2-skills-$lang');
      await tester.tap(find.text(skill.title).first);
      await tester.pump(const Duration(milliseconds: 300));
      await shoot(tester, 'rw-3-awarded-$lang');
      await tester.pumpAndSettle();

      final award = server.posts.firstWhere((p) => p.method == 'rewards.award');
      expect(award.body['skill'], skill.code);
      expect(award.body['student_group'], board.groupId);
      expect(award.body['students'], contains(pupil.id));

      await tester.tap(find.text(ar ? 'تراجع' : 'Undo').first);
      await tester.pumpAndSettle();
      final undo = server.posts.firstWhere((p) => p.method == 'rewards.undo');
      expect(undo.body['entries'], contains('MS-RWD-T-1'));
      expect(tester.takeException(), isNull);
      expect(server.misses, isEmpty, reason: server.misses.join('\n'));
    });

    testWidgets('classroom: the whole class in one tap ($lang)', (
      tester,
    ) async {
      phone(tester);
      final server = FakeServer();
      final board = ClassBoard.fromJson(
        Map<String, dynamic>.from(teacherLive['rewards.board'] as Map),
      );
      server.onPost['rewards.award'] = (body) => {'awarded': [], 'skipped': []};
      final (api, app) = await teacher(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: ClassModeScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(ar ? 'الصف كله' : 'Whole class'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(board.skills.last.title).first);
      await tester.pumpAndSettle();
      final award = server.posts.firstWhere((p) => p.method == 'rewards.award');
      for (final s in board.students) {
        expect(award.body['students'], contains(s.id));
      }
    });

    testWidgets('pupil: level, badges, character editor ($lang)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final server = FakeServer(fixtures: studentLive);
      server.onPost['rewards.save_avatar'] = (body) => {
        'avatar': {'body': 1, 'eyes': 1, 'mouth': 1, 'bg': 1, 'acc': 'cap'},
      };
      final (api, app) = await family(server);
      await tester.pumpWidget(
        host(api, app, const Scaffold(body: RewardsScreen()), locale: lang),
      );
      await tester.pumpAndSettle();
      await shoot(tester, 'rw-4-pupil-$lang');
      expect(find.textContaining(ar ? 'المستوى' : 'Level'), findsWidgets);
      expect(find.text(ar ? 'الأوسمة' : 'Badges'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.edit_rounded));
      await tester.pumpAndSettle();
      await shoot(tester, 'rw-5-editor-$lang');
      await tester.tap(find.text(ar ? 'حفظ' : 'Save'));
      await tester.pumpAndSettle();
      expect(
        server.posts.map((p) => p.method),
        contains('rewards.save_avatar'),
      );

      await tester.tap(find.text(ar ? 'كأس الشعب' : 'Section cup'));
      await tester.pumpAndSettle();
      await shoot(tester, 'rw-6-cup-$lang');
      expect(find.text('🥇'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(server.misses, isEmpty, reason: server.misses.join('\n'));
    });
  }
}
