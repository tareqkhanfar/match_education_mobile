import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/models/models.dart';
import 'package:match_education/theme/nav.dart';

void main() {
  group('NavStack', () {
    test('يبدأ من الرئيسية ولا يمكن الرجوع', () {
      final nav = NavStack();
      expect(nav.current, AppScreen.home);
      expect(nav.canPop, isFalse);
      // الرجوع من الجذر يترك النظام يخرج من التطبيق.
      expect(nav.pop(), isFalse);
    });

    test('فتح شاشة ثم الرجوع يعيدنا لما قبلها', () {
      final nav = NavStack();
      nav.push(AppScreen.menu);
      nav.push(AppScreen.wellbeing);
      expect(nav.current, AppScreen.wellbeing);
      expect(nav.canPop, isTrue);

      expect(nav.pop(), isTrue);
      expect(nav.current, AppScreen.menu);
      expect(nav.pop(), isTrue);
      expect(nav.current, AppScreen.home);
      expect(nav.pop(), isFalse);
    });

    test('فتح شاشة موجودة ينقلها للأعلى بدل تكرارها', () {
      final nav = NavStack();
      nav.push(AppScreen.menu);
      nav.push(AppScreen.fees);
      nav.push(AppScreen.menu); // العودة للقائمة
      expect(nav.current, AppScreen.menu);
      // لولا النقل لصار العمق 4 واحتاج المستخدم ضغطتين للخروج من القائمة.
      expect(nav.depth, 3);
      expect(nav.entries, [AppScreen.home, AppScreen.fees, AppScreen.menu]);
    });

    test('فتح الشاشة الحالية لا يغيّر شيئاً', () {
      final nav = NavStack();
      nav.push(AppScreen.menu);
      expect(nav.push(AppScreen.menu), isFalse);
      expect(nav.depth, 2);
    });

    test('التبويب يبدأ مساراً جديداً ولا يُكدّس', () {
      final nav = NavStack();
      nav.push(AppScreen.menu);
      nav.push(AppScreen.surveys);
      expect(nav.depth, 3);

      nav.selectTab(AppScreen.grades);
      expect(nav.current, AppScreen.grades);
      // بعد اختيار تبويب لا يوجد ما نرجع إليه — كسلوك التبويبات المعتاد.
      expect(nav.canPop, isFalse);
      expect(nav.depth, 1);
    });

    test('إعادة اختيار نفس التبويب من جذره لا تفعل شيئاً', () {
      final nav = NavStack();
      expect(nav.selectTab(AppScreen.home), isFalse);
    });

    test('اختيار التبويب الحالي بعد التعمّق يعيد للجذر', () {
      final nav = NavStack(AppScreen.home);
      nav.push(AppScreen.menu);
      // ضغط تبويب الرئيسية وهو التبويب الحالي يجب أن يُخرجنا من القائمة.
      expect(nav.selectTab(AppScreen.home), isTrue);
      expect(nav.current, AppScreen.home);
      expect(nav.canPop, isFalse);
    });
  });

  group('القائمة شاشة الهبوط', () {
    test('الجذر هو القائمة، والرجوع منها يخرج من التطبيق', () {
      final nav = NavStack(AppScreen.menu);
      expect(nav.current, AppScreen.menu);
      expect(nav.canPop, isFalse);
      expect(nav.pop(), isFalse, reason: 'الرجوع من الجذر يترك النظام يخرج');
    });

    test('الرجوع من أي شاشة ينتهي عند القائمة', () {
      final nav = NavStack(AppScreen.menu);
      nav.push(AppScreen.grades);
      nav.push(AppScreen.mail);
      expect(nav.pop(), isTrue);
      expect(nav.current, AppScreen.grades);
      expect(nav.pop(), isTrue);
      expect(nav.current, AppScreen.menu);
      expect(nav.pop(), isFalse);
    });

    test('الرئيسية تبويب داخل القائمة لا فوقها', () {
      final nav = NavStack(AppScreen.menu);
      nav.selectTab(AppScreen.home);
      expect(nav.current, AppScreen.home);
      expect(nav.canPop, isFalse, reason: 'التبويب يبدأ مساراً ولا يُكدّس');
    });
  });

  group('الوحدات الجديدة موصولة', () {
    test('لكل شاشة جديدة عنوان ووصف بلغتين', () {
      for (final screen in [
        AppScreen.mail,
        AppScreen.community,
        AppScreen.gallery,
        AppScreen.printRequests,
      ]) {
        final meta = screenMeta[screen];
        expect(meta, isNotNull, reason: '$screen بلا عنوان');
        expect(meta!.title.ar, isNotEmpty);
        expect(meta.title.en, isNotEmpty);
        expect(meta.sub.ar, isNotEmpty);
        expect(meta.sub.en, isNotEmpty);
      }
    });

    test('كل دور يصل للمراسلات والمجتمع والمعرض', () {
      for (final role in Role.values) {
        final reachable = <AppScreen>{
          for (final g in menuGroupsByRole[role] ?? const [])
            for (final e in g.items) ?e.screen,
          for (final t in tabsByRole[role] ?? const []) t.screen,
        };
        for (final screen in [
          AppScreen.mail,
          AppScreen.community,
          AppScreen.gallery,
        ]) {
          expect(reachable, contains(screen), reason: '$role لا يصل $screen');
        }
      }
    });

    test('طلبات الطباعة للطاقم وحده', () {
      for (final role in [Role.student, Role.parent]) {
        final reachable = <AppScreen>{
          for (final g in menuGroupsByRole[role] ?? const [])
            for (final e in g.items) ?e.screen,
        };
        expect(reachable, isNot(contains(AppScreen.printRequests)));
      }
    });
  });

  group('ترتيب تبويبات الأسرة', () {
    test('وليّ الأمر: المتابعة، المجتمع، القائمة، الحضور، المراسلات', () {
      expect(tabsByRole[Role.parent]!.map((t) => t.screen).toList(), [
        AppScreen.home,
        AppScreen.community,
        AppScreen.menu,
        AppScreen.attendance,
        AppScreen.mail,
      ]);
    });

    test('الطالب: الرئيسية، المجتمع، القائمة، علاماتي، واجباتي، المراسلات', () {
      expect(tabsByRole[Role.student]!.map((t) => t.screen).toList(), [
        AppScreen.home,
        AppScreen.community,
        AppScreen.menu,
        AppScreen.grades,
        AppScreen.assignments,
        AppScreen.mail,
      ]);
    });

    test('وليّ الأمر والطالب يفتحان على الرئيسية لا المجتمع', () {
      expect(landingScreenFor(Role.parent), AppScreen.home);
      expect(landingScreenFor(Role.student), AppScreen.home);
    });

    test('شاشة الهبوط دائماً تبويب ظاهر في الشريط', () {
      for (final role in Role.values) {
        final tabs = tabsByRole[role]!.map((t) => t.screen);
        expect(tabs, contains(landingScreenFor(role)), reason: '$role');
      }
    });
  });
}
