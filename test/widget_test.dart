import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/models/models.dart';

void main() {
  group('monogram', () {
    test('takes the first letter of the first two words', () {
      expect(monogram('نور سامي الأحمد'), 'نس');
    });

    test('drops the teacher honorific', () {
      expect(monogram('أ. هيثم درويش'), 'هد');
    });

    test('handles a single name', () {
      expect(monogram('رنا'), 'ر');
    });

    test('is empty for an empty name', () {
      expect(monogram(''), '');
    });
  });

  group('money', () {
    test('groups thousands and appends the shekel sign', () {
      expect(money(1500), '1,500 ₪');
      expect(money(182000), '182,000 ₪');
    });

    test('handles zero and null', () {
      expect(money(0), '0 ₪');
      expect(money(null), '0 ₪');
    });

    test('keeps the sign in front of a negative balance', () {
      expect(money(-450), '-450 ₪');
    });
  });

  group('Session', () {
    test('reads the role and scope the backend resolved', () {
      final session = Session.fromJson({
        'user': 'noor@match.edu',
        'email': 'noor@match.edu',
        'role': 'parent',
        'name': 'سامي الأحمد',
        'scope': {
          'guardian': 'GUARD-001',
          'students': ['STU-1', 'STU-2'],
          'children': [
            {'id': 'STU-1', 'name': 'نور'},
            {'id': 'STU-2', 'name': 'يوسف'},
          ],
        },
        'context': {
          'academic_year': '2025-2026',
          'academic_term': 'الفصل الثاني',
        },
      });

      expect(session.role, Role.parent);
      expect(session.scope.children.length, 2);
      expect(session.academicTerm, 'الفصل الثاني');
    });

    test('falls back to student when the role is unknown', () {
      final session = Session.fromJson({'name': 'x', 'scope': null});
      expect(session.role, Role.student);
    });
  });

  group('ScheduleSlot', () {
    test('trims seconds off the backend times', () {
      final slot = ScheduleSlot.fromJson({
        'from_time': '08:00:00',
        'to_time': '08:45:00',
        'subject': 'رياضيات',
        'teacher': 'أ. هيثم درويش',
        'room': 'قاعة 12',
      });
      expect(slot.start, '08:00');
      expect(slot.end, '08:45');
      expect(slot.meta, 'أ. هيثم درويش · قاعة 12');
    });
  });

  group('AssignmentRow', () {
    test('accepts submitted as a bool or a count', () {
      expect(AssignmentRow.fromJson({'submitted': true}).submitted, 1);
      expect(AssignmentRow.fromJson({'submitted': 24}).submitted, 24);
      expect(AssignmentRow.fromJson({'submitted': null}).submitted, 0);
    });
  });
}
