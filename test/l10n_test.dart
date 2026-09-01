import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/l10n/strings.dart';
import 'package:match_education/models/models.dart';
import 'package:match_education/theme/nav.dart';

void main() {
  group('L — نص ثنائي اللغة', () {
    test('يعيد النص وفق اللغة', () {
      const l = L('حضوري', 'My attendance');
      expect(l(AppLanguage.ar), 'حضوري');
      expect(l(AppLanguage.en), 'My attendance');
    });
  });

  group('تغطية الترجمة في التنقّل', () {
    /// أي تسمية إنجليزية مطابقة للعربية تعني أنها لم تُترجم فعلاً.
    void expectTranslated(L label, String where) {
      expect(
        label.en,
        isNot(equals(label.ar)),
        reason: 'لم تُترجم: "${label.ar}" في $where',
      );
      expect(label.en.trim(), isNotEmpty, reason: 'إنجليزية فارغة في $where');
    }

    test('كل التبويبات مترجمة للأدوار الخمسة', () {
      for (final entry in tabsByRole.entries) {
        for (final tab in entry.value) {
          expectTranslated(tab.label, 'tabs/${entry.key.name}');
        }
      }
    });

    test('كل عناصر القوائم ومجموعاتها مترجمة', () {
      for (final entry in menuGroupsByRole.entries) {
        for (final group in entry.value) {
          expectTranslated(group.title, 'group/${entry.key.name}');
          for (final item in group.items) {
            expectTranslated(item.label, 'menu/${entry.key.name}');
          }
        }
      }
    });

    test('عناوين الشاشات وأوصافها مترجمة', () {
      for (final entry in screenMeta.entries) {
        expectTranslated(entry.value.title, 'meta/${entry.key.name}');
        // الوصف قد يكون فارغاً، لكنه إن وُجد يجب أن يُترجم.
        if (entry.value.sub.ar.isNotEmpty) {
          expectTranslated(entry.value.sub, 'meta.sub/${entry.key.name}');
        }
      }
    });

    test('عناوين الصفحات الرئيسية مترجمة', () {
      for (final entry in homeTitles.entries) {
        expectTranslated(entry.value, 'home/${entry.key.name}');
      }
    });

    test('عنوان بطاقة اليوم مترجم للكادر والعائلة', () {
      expectTranslated(timelineTitle(Role.teacher), 'timeline/staff');
      expectTranslated(timelineTitle(Role.student), 'timeline/family');
    });
  });

  group('Strings', () {
    test('كل مفاتيح Strings لها ترجمة مختلفة', () {
      const ar = Strings(AppLanguage.ar);
      const en = Strings(AppLanguage.en);
      // عيّنة تمثيلية: أزرار ورسائل أخطاء وعناوين.
      final pairs = <String, (String, String)>{
        'signIn': (ar.signIn, en.signIn),
        'retry': (ar.retry, en.retry),
        'errNetwork': (ar.errNetwork, en.errNetwork),
        'errAuth': (ar.errAuth, en.errAuth),
        'changePassword': (ar.changePassword, en.changePassword),
        'darkMode': (ar.darkMode, en.darkMode),
      };
      pairs.forEach((key, v) {
        expect(v.$1, isNotEmpty, reason: '$key عربي فارغ');
        expect(v.$2, isNotEmpty, reason: '$key إنجليزي فارغ');
        expect(v.$1, isNot(equals(v.$2)), reason: '$key غير مترجم');
      });
    });
  });

  group('النصوص ذات المتغيّرات', () {
    const ar = Strings(AppLanguage.ar);
    const en = Strings(AppLanguage.en);

    test('القيمة تُدرَج فعلاً ولا تظهر كنص حرفي', () {
      // خطأ التهريب (\$money) يجعل الرقم يظهر كـ "\$money" للمستخدم.
      expect(ar.amountOutstanding('1,500 ₪'), contains('1,500'));
      expect(en.amountOutstanding('1,500 ₪'), contains('1,500'));
      expect(ar.amountOutstanding('x'), isNot(contains(r'$money')));

      expect(ar.rankInClass(4, 28), contains('4'));
      expect(ar.rankInClass(4, 28), contains('28'));
      expect(en.rankInClass(4, 28), 'Rank 4 of 28 in class');

      expect(ar.percentThisTerm(96), startsWith('96%'));
      expect(en.sessionEndsIn(5), contains('5'));
      expect(en.seatsLeft(3, 25), '3 of 25 left');
    });

    test('الإنجليزية تصرّف الجمع، والعربية تبقى كما هي', () {
      expect(en.assignmentsDue(1), '1 assignment due');
      expect(en.assignmentsDue(3), '3 assignments due');
      // العربية لا تصرّف هنا: «1 واجباً مستحقاً» و«3 واجباً مستحقاً».
      expect(ar.assignmentsDue(1), '1 واجباً مستحقاً');
      expect(ar.assignmentsDue(3), '3 واجباً مستحقاً');

      expect(en.daysCount(1), '1 day');
      expect(en.daysCount(7), '7 days');
      expect(en.questionsCount(1), '1 question');
    });

    test('«غداً» حالة خاصة في العدّ التنازلي', () {
      expect(ar.inDays(1), 'غداً');
      expect(en.inDays(1), 'Tomorrow');
      expect(ar.inDays(5), contains('5'));
      expect(en.inDays(5), 'In 5 days');
    });

    test('كل دالّة معامَلة تختلف بين اللغتين', () {
      final pairs = <String, (String, String)>{
        'assignmentsDue': (ar.assignmentsDue(2), en.assignmentsDue(2)),
        'lessonsToday': (ar.lessonsToday(5), en.lessonsToday(5)),
        'dueOn': (ar.dueOn('20/08'), en.dueOn('20/08')),
        'returnBy': (ar.returnBy('20/08'), en.returnBy('20/08')),
        'failedAttempts': (ar.failedAttempts(3), en.failedAttempts(3)),
      };
      pairs.forEach((k, v) {
        expect(v.$1, isNot(equals(v.$2)), reason: '$k غير مترجم');
      });
    });
  });

  group('رسائل الأخطاء ثنائية اللغة', () {
    test('كل نوع فشل له رسالة بالعربية والإنجليزية', () {
      for (final kind in ApiFailure.values) {
        final e = ApiError('technical', 0, kind: kind);
        final ar = e.displayIn(true);
        final en = e.displayIn(false);
        expect(ar, isNotEmpty, reason: '$kind عربي فارغ');
        expect(en, isNotEmpty, reason: '$kind إنجليزي فارغ');
        expect(ar, isNot(equals(en)), reason: '$kind غير مترجم');
        // المستخدم يجب ألا يرى النصّ التقني.
        expect(en, isNot(equals('technical')));
      }
    });

    test('رسالة الخادم تُفضَّل على النص الافتراضي', () {
      final e = ApiError('Nope', 400, messageAr: 'غير مسموح');
      expect(e.displayIn(true), 'غير مسموح');
      // بالإنجليزية نُظهر رسالة الخادم الإنجليزية.
      expect(e.displayIn(false), 'Nope');
    });
  });

  group('تسميات الأدوار', () {
    test('كل دور مترجم', () {
      const ar = Strings(AppLanguage.ar);
      const en = Strings(AppLanguage.en);
      for (final role in Role.values) {
        expect(ar.roleLabel(role), isNotEmpty);
        expect(en.roleLabel(role), isNotEmpty);
        expect(ar.roleLabel(role), isNot(equals(en.roleLabel(role))));
      }
    });
  });

  group('جداول التسميات القادمة من الخادم', () {
    /// الخادم يرسل هذه بالعربية وحدها، فالإنجليزية مسؤوليتنا.
    void expectTableTranslated(Map<String, L> table, String name) {
      expect(table, isNotEmpty, reason: '$name فارغ');
      table.forEach((code, label) {
        expect(label.ar.trim(), isNotEmpty, reason: '$name/$code عربية فارغة');
        expect(
          label.en.trim(),
          isNotEmpty,
          reason: '$name/$code إنجليزية فارغة',
        );
        expect(
          label.en,
          isNot(equals(label.ar)),
          reason: 'لم تُترجم: $name/$code',
        );
      });
    }

    test('تقديرات العلامات مترجمة', () {
      expectTableTranslated(gradeBandLabels, 'gradeBandLabels');
      // الرموز الثمانية التي يرسلها الخادم.
      expect(gradeBandLabels.keys, hasLength(8));
    });

    test('أنواع مكوّنات العلامة مترجمة', () {
      expectTableTranslated(componentTypeLabels, 'componentTypeLabels');
    });

    test('أنواع منشورات المجتمع وجمهورها مترجمة', () {
      expectTableTranslated(communityPostTypes, 'communityPostTypes');
      expectTableTranslated(communityAudiences, 'communityAudiences');
    });

    test('حالات تسليم الواجب مترجمة', () {
      expectTableTranslated(submissionStatusLabels, 'submissionStatusLabels');
      // الخادم لا يترجم Pending/Viewed، فهما مسؤوليتنا كاملةً.
      expect(submissionStatusLabels.keys, contains('Pending'));
      expect(submissionStatusLabels.keys, contains('Viewed'));
    });

    test('أنواع نماذج التقييم وحالات المواعيد مترجمة', () {
      expectTableTranslated(evaluationFormTypes, 'evaluationFormTypes');
      expectTableTranslated(
        appointmentStatusLabels,
        'appointmentStatusLabels',
      );
    });

    test('مجموعتا الحالات لا تتقاطعان خطأً', () {
      // كل حالة «مرصودة» هي أيضاً «مُسلّمة»، والعكس ليس صحيحاً.
      expect(gradedStatuses.difference(submittedStatuses), isEmpty);
      expect(submittedStatuses.contains('Viewed'), isFalse);
      expect(submittedStatuses.contains('Pending'), isFalse);
    });

    test('حالات وأنواع طلبات الطباعة مترجمة', () {
      expectTableTranslated(printStatusLabels, 'printStatusLabels');
      expectTableTranslated(printTypeLabels, 'printTypeLabels');
    });
  });
}
