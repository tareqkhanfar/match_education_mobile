// أشكال حقيقية ملتقطة من test3.matchprosys.com.
//
// الغرض: لو غيّر الباك اند شكل الرد، يفشل هذا الاختبار بدل أن تظهر
// الشاشة فارغة على جهاز المستخدم. الملف `fixtures_live.json` مأخوذ
// حرفياً من السيرفر الحي.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/models/models.dart';

void main() {
  late Map<String, dynamic> fx;

  setUpAll(() {
    fx =
        jsonDecode(File('test/fixtures_live.json').readAsStringSync())
            as Map<String, dynamic>;
  });

  group('academics.timetable', () {
    test('the days map is keyed by the Arabic weekday name', () {
      final days = (fx['timetable'] as Map)['days'] as Map<String, dynamic>;
      expect(days, isNotEmpty);
      // لو رجعت المفاتيح بالإنجليزية ستظهر شاشة الجدول فارغة.
      expect(days.keys.first, matches(RegExp(r'[؀-ۿ]')));
    });

    test('a slot carries subject, times and teacher', () {
      final days = (fx['timetable'] as Map)['days'] as Map<String, dynamic>;
      final list =
          days.values.firstWhere((v) => (v as List).isNotEmpty) as List;
      final slot = ScheduleSlot.fromJson(list.first as Map<String, dynamic>);
      expect(slot.subject, isNotEmpty);
      expect(slot.start, hasLength(5));
      expect(slot.end, hasLength(5));
      expect(slot.meta, isNotEmpty);
    });
  });

  test('attendance.my_groups rows map onto GroupRef', () {
    final rows = fx['groups'] as List;
    expect(rows, isNotEmpty);
    final g = GroupRef.fromJson(rows.first as Map<String, dynamic>);
    expect(g.name, isNotEmpty);
    expect(g.label, isNotEmpty);
    expect(g.students, greaterThan(0));
  });

  test('assignments carry a submitted/total pair for the teacher view', () {
    final rows = fx['assignments'] as List;
    expect(rows, isNotEmpty);
    final a = AssignmentRow.fromJson(rows.first as Map<String, dynamic>);
    expect(a.id, isNotEmpty);
    expect(a.title, isNotEmpty);
    expect(a.total, isNotNull);
  });

  group('notifications.feed', () {
    test('items use category + tone, not type', () {
      final items = (fx['notifications'] as Map)['items'] as List;
      expect(items, isNotEmpty);
      final n = NotificationRow.fromJson(items.first as Map<String, dynamic>);
      expect(n.title, isNotEmpty);
      // `category` هو الاسم الفعلي؛ نخزّنه في `type`.
      expect(n.type, isNotEmpty);
      expect(n.tone, isNotEmpty);
    });
  });

  test('fees.list_fees rows map onto FeeRow', () {
    final items = (fx['fees'] as Map)['items'] as List;
    if (items.isEmpty) return;
    final f = FeeRow.fromJson(items.first as Map<String, dynamic>);
    expect(f.id, isNotEmpty);
    expect(f.total, greaterThanOrEqualTo(0));
    expect(['paid', 'partial', 'late', 'draft', 'unpaid'], contains(f.status));
  });

  group('announcements are HTML', () {
    test('stripHtml turns a stored body into readable text', () {
      // نص حقيقي من communication.list_announcements على السيرفر.
      const body =
          '<p>منافسات رياضية بين الشُعب في ملعب المدرسة مع جوائز للفرق الفائزة.</p>';
      final row = AnnouncementRow.fromJson({
        'id': 'x',
        'title': 'ت',
        'body': body,
        'date': '2026-08-05',
      });
      expect(row.plainBody, isNot(contains('<')));
      expect(row.plainBody, startsWith('منافسات'));
    });

    test('breaks and entities survive as text', () {
      // كل وسم إغلاق يعطي سطراً واحداً، والأخير يزيله trim.
      expect(stripHtml('<p>a</p><p>b</p>'), 'a\nb');
      expect(stripHtml('x&nbsp;&amp;&nbsp;y'), 'x & y');
      expect(stripHtml('one<br>two'), 'one\ntwo');
      expect(stripHtml(''), '');
    });
  });

  group('gradebook', () {
    test('term_grades exposes overall + subjects', () {
      final g = fx['term_grades'] as Map<String, dynamic>;
      expect(g['overall'], isNotNull);
      expect(g['subjects'], isA<List>());
      final s = (g['subjects'] as List).first as Map<String, dynamic>;
      // الشاشة تعتمد على هذه الحقول لرسم الأشرطة.
      expect(s['course'], isNotNull);
      expect(s['percentage'] ?? s['final'], isNotNull);
      expect(s['label'], isNotNull);
    });

    test('class_standing uses camelCase rank/classSize', () {
      final st = fx['class_standing'] as Map<String, dynamic>;
      if (st['available'] == false) return;
      expect(st['rank'], isNotNull);
      expect(st['classSize'], isNotNull);
    });
  });

  // ---------------------------------------------------------- الأقسام الجديدة

  test('activities carry counts and the viewer\'s own enrolments', () {
    final items = (fx['activities'] as Map)['items'] as List;
    if (items.isEmpty) return;
    final a = items.first as Map<String, dynamic>;
    expect(a['id'], isNotEmpty);
    // «registered» عدد لا منطقي، وتسجيلات المستخدم في my_enrolments.
    expect(a['registered'], isA<int>());
    expect(a['my_enrolments'], isA<List>());
    expect(a['type_label'], isNotEmpty);
    expect(a['status_label'], isNotEmpty);
  });

  test('resources are grouped by course, with url or files', () {
    final subjects = (fx['resources'] as Map)['subjects'] as List;
    if (subjects.isEmpty) return;
    final group = subjects.first as Map<String, dynamic>;
    expect(group['course'], isNotNull);
    final items = group['items'] as List;
    expect(items, isNotEmpty);
    final r = ResourceRow.fromJson(items.first as Map<String, dynamic>);
    expect(r.id, isNotEmpty);
    expect(r.title, isNotEmpty);
    // لا بد من هدف يُفتح، وإلا فالبطاقة بلا فائدة.
    expect(r.target, isNotNull);
    expect(r.plainDescription, isNot(contains('<')));
  });

  test('surveys.list_surveys rows map onto SurveyRow', () {
    final rows = fx['surveys'] as List;
    if (rows.isEmpty) return;
    final s = SurveyRow.fromJson(rows.first as Map<String, dynamic>);
    expect(s.id, isNotEmpty);
    expect(s.title, isNotEmpty);
    expect(s.statusLabel, isNotEmpty);
  });

  test('wellbeing.list_behaviour uses Arabic type + English type_raw', () {
    final rows = (fx['behaviour'] as Map)['items'] as List;
    if (rows.isEmpty) return;
    final b = BehaviourRow.fromJson(rows.first as Map<String, dynamic>);
    expect(b.id, isNotEmpty);
    expect(b.studentName, isNotEmpty);
    expect(b.type, isNotEmpty);
    // `isPositive` يعتمد على type_raw لا على النص العربي.
    expect(b.typeRaw.toLowerCase(), anyOf('positive', 'negative'));
  });

  test('wellbeing.list_health_records rows map onto HealthRecord', () {
    final rows = (fx['health'] as Map)['items'] as List;
    if (rows.isEmpty) return;
    final h = HealthRecord.fromJson(rows.first as Map<String, dynamic>);
    expect(h.student, isNotEmpty);
    expect(h.studentName, isNotEmpty);
  });

  group('communication', () {
    test('inbox rows carry from_user so a reply can be addressed', () {
      final rows = fx['inbox'] as List;
      if (rows.isEmpty) return;
      final m = MessageRow.fromJson(rows.first as Map<String, dynamic>);
      expect(m.thread, isNotEmpty);
      // بدون from_user لا يمكن الرد على المحادثة.
      expect(m.fromUser, isNotEmpty);
    });

    test('announcements bodies are HTML and strip cleanly', () {
      final rows = fx['announcements'] as List;
      if (rows.isEmpty) return;
      final a = AnnouncementRow.fromJson(rows.first as Map<String, dynamic>);
      expect(a.title, isNotEmpty);
      expect(a.plainBody, isNot(contains('<p>')));
    });

    test('contacts carry a user id and an Arabic role label', () {
      final rows = fx['contacts'] as List;
      if (rows.isEmpty) return;
      final c = ContactRef.fromJson(rows.first as Map<String, dynamic>);
      expect(c.user, contains('@'));
      expect(c.name, isNotEmpty);
    });
  });

  // ------------------------------------------------- أشكال أدوار العائلة

  test('alerts.my_alerts يستخدم المفتاح alerts لا items', () {
    final d = fx['my_alerts'] as Map<String, dynamic>;
    // لو قرأنا `items` لظهرت شاشة التنبيهات فارغة دائماً للطالب.
    expect(d.containsKey('alerts'), isTrue);
    expect(d['count'], isNotNull);
  });

  test('surveys.pending_required يستخدم المفتاح surveys', () {
    final d = fx['pending_surveys'] as Map<String, dynamic>;
    expect(d.containsKey('surveys'), isTrue);
  });

  test('list_behaviour يحمل summary جاهزاً فلا نحتاج نداءً ثانياً', () {
    final page = BehaviourPage.fromJson(
      fx['behaviour_student'] as Map<String, dynamic>,
    );
    expect(page.rows, isNotEmpty);
    // net_points يجمع الإيجابي والسلبي — وهو ما تعرضه بطاقة الرصيد.
    expect(page.negative + page.positive, greaterThan(0));
    expect(page.hasSummary, isTrue);
  });

  test('get_health_record يضع الملف داخل record بأسماء حقول أطول', () {
    final h = HealthRecord.fromJson(
      fx['health_detail'] as Map<String, dynamic>,
    );
    expect(h.student, isNotEmpty);
    expect(h.studentName, isNotEmpty);
    // emergency_contact_name لا emergency_contact.
    expect(h.emergencyContact, isNotNull);
    // visits قائمة هنا وعدد في القائمة العامة.
    expect(h.visits, greaterThanOrEqualTo(0));
  });

  group('لوحات الأدوار', () {
    test('لوحة الطالب تحمل kpi وجدول اليوم', () {
      final d = fx['student_dashboard'] as Map<String, dynamic>;
      expect(d['kpi'], isA<Map>());
      expect(d.containsKey('today_schedule'), isTrue);
    });

    test('لوحة ولي الأمر تحمل children لا kpi مباشرة', () {
      final d = fx['parent_dashboard'] as Map<String, dynamic>;
      // شاشة ولي الأمر تعتمد على child_overview لكل ابن.
      expect(d['children'], isA<List>());
      expect(d.containsKey('announcements'), isTrue);
    });
  });

  // ------------------------------------------------- وحدات الإدارة

  test('students.list_students يفكّ إلى StudentRow بالرسوم والمعدل', () {
    final items = (fx['students'] as Map)['items'] as List;
    expect(items, isNotEmpty);
    final s = StudentRow.fromJson(items.first as Map<String, dynamic>);
    expect(s.id, isNotEmpty);
    expect(s.name, isNotEmpty);
    // feeTotal/feePaid بأسماء camelCase في هذه النقطة تحديداً.
    expect(s.feeOutstanding, greaterThanOrEqualTo(0));
  });

  test('academics.list_classes يفكّ إلى ClassRow مع السعة', () {
    final rows = fx['classes'] as List;
    expect(rows, isNotEmpty);
    final c = ClassRow.fromJson(rows.first as Map<String, dynamic>);
    expect(c.name, isNotEmpty);
    expect(c.label, isNotEmpty);
    expect(c.students, greaterThanOrEqualTo(0));
    // نسبة الامتلاء لا تتجاوز 1 حتى لو زاد العدد عن السعة.
    expect(c.fillRatio, lessThanOrEqualTo(1.0));
  });

  test('academics.list_teachers: instructor_name هو الاسم المعروض', () {
    final rows = fx['teachers'] as List;
    expect(rows, isNotEmpty);
    final t = TeacherRow.fromJson(rows.first as Map<String, dynamic>);
    expect(t.id, isNotEmpty);
    expect(t.name, isNotEmpty);
  });

  test('academics.list_subjects: course_name هو اسم المادة', () {
    final rows = fx['subjects'] as List;
    expect(rows, isNotEmpty);
    final s = SubjectRow.fromJson(rows.first as Map<String, dynamic>);
    expect(s.id, isNotEmpty);
    expect(s.name, isNotEmpty);
  });

  test('students.list_guardians يكشف وجود حساب دخول', () {
    final items = (fx['guardians'] as Map)['items'] as List;
    expect(items, isNotEmpty);
    final g = GuardianRow.fromJson(items.first as Map<String, dynamic>);
    expect(g.id, isNotEmpty);
    expect(g.name, isNotEmpty);
    // hasLogin يحدّد إن كان ولي الأمر يستطيع استخدام التطبيق.
    expect(g.hasLogin, isA<bool>());
  });

  group('admissions', () {
    test('الصفوف بأسماء camelCase مع نبرة اللون جاهزة', () {
      final items = (fx['applicants'] as Map)['items'] as List;
      expect(items, isNotEmpty);
      final a = ApplicantRow.fromJson(items.first as Map<String, dynamic>);
      expect(a.id, isNotEmpty);
      expect(a.statusLabel, isNotEmpty);
      expect(
        a.statusTone,
        anyOf('success', 'warning', 'danger', 'info', 'muted'),
      );
    });

    test('get_applicant يعيد allowedMoves فلا نعرض إجراءً مرفوضاً', () {
      final d = fx['applicant_detail'] as Map<String, dynamic>;
      expect(d.containsKey('allowedMoves'), isTrue);
      final moves = (d['allowedMoves'] as List).cast<String>();
      // كل انتقال معروض لا بد أن يكون من الحالات الأربع المعروفة.
      for (final m in moves) {
        expect(m, anyOf('Applied', 'Approved', 'Rejected', 'Admitted'));
      }
    });

    test('counts تحمل عدّاداً لكل حالة', () {
      final counts =
          (fx['applicants'] as Map)['counts'] as Map<String, dynamic>;
      expect(counts.keys, containsAll(['Applied', 'Approved', 'Rejected']));
    });
  });

  test('enrollment.list_enrollments يفكّ إلى EnrollmentRow مع docstatus', () {
    final items = (fx['enrollments'] as Map)['items'] as List;
    if (items.isEmpty) return;
    final e = EnrollmentRow.fromJson(items.first as Map<String, dynamic>);
    expect(e.id, isNotEmpty);
    expect(e.studentName, isNotEmpty);
    // 0 مسودة · 1 معتمد · 2 ملغى.
    expect(e.docstatus, inInclusiveRange(0, 2));
  });

  // ------------------------------------ شاشات الطالب وولي الأمر الجديدة

  test('resources.list_books يفكّ إلى BookRow مع النسخ المتاحة', () {
    final items = (fx['books'] as Map)['items'] as List;
    expect(items, isNotEmpty);
    final b = BookRow.fromJson(items.first as Map<String, dynamic>);
    expect(b.id, isNotEmpty);
    expect(b.title, isNotEmpty);
    expect(b.availableCopies, lessThanOrEqualTo(b.totalCopies));
  });

  test('resources.list_loans: status عربي و status_raw إنجليزي', () {
    final items = (fx['loans'] as Map)['items'] as List;
    if (items.isEmpty) return;
    final l = LoanRow.fromJson(items.first as Map<String, dynamic>);
    expect(l.bookTitle, isNotEmpty);
    // التمييز يعتمد على status_raw لا على النص العربي.
    expect(l.statusRaw, isNotEmpty);
  });

  test('resources.list_routes يفكّ إلى RouteRow ويقصّر الأوقات', () {
    final rows = fx['routes'] as List;
    expect(rows, isNotEmpty);
    final r = RouteRow.fromJson(rows.first as Map<String, dynamic>);
    expect(r.id, isNotEmpty);
    expect(r.name, isNotEmpty);
    // `7:00:00` تُعرض `07:00`.
    if (r.departure.isNotEmpty) expect(r.departure, hasLength(5));
  });

  test('transport assignments تربط الطالب بخط وموقف', () {
    final items = (fx['transport'] as Map)['items'] as List;
    if (items.isEmpty) return;
    final t = TransportAssignment.fromJson(items.first as Map<String, dynamic>);
    expect(t.student, isNotEmpty);
    expect(t.routeName, isNotNull);
  });

  group('التقويم الدراسي', () {
    test('holidays تميّز عطلة نهاية الأسبوع عن الرسمية', () {
      final hs = ((fx['holidays'] as Map)['holidays'] as List)
          .cast<Map<String, dynamic>>();
      expect(hs, isNotEmpty);
      // بدون weeklyOff تغرق القائمة بـ108 سبت وجمعة.
      expect(hs.first.containsKey('weeklyOff'), isTrue);
      expect(hs.first['date'], isNotNull);
    });

    test('upcoming_holidays تحمل inDays و isToday', () {
      final d = fx['upcoming_holidays'] as Map<String, dynamic>;
      expect(d.containsKey('todayIsHoliday'), isTrue);
      final hs = (d['holidays'] as List).cast<Map<String, dynamic>>();
      if (hs.isEmpty) return;
      expect(hs.first['inDays'], isNotNull);
      expect(hs.first['reason'], isNotNull);
    });
  });

  group('أمان الحساب', () {
    test('sign_in_history يحمل السجل وعدد المحاولات الفاشلة', () {
      final d = fx['sign_in_history'] as Map<String, dynamic>;
      expect(d['history'], isA<List>());
      final rows = (d['history'] as List).cast<Map<String, dynamic>>();
      if (rows.isEmpty) return;
      // التمييز بين دخول وخروج ونجاح وفشل يعتمد على هذين الحقلين.
      expect(rows.first.containsKey('operation'), isTrue);
      expect(rows.first.containsKey('success'), isTrue);
    });

    test('active_sessions يحمل قائمة الجلسات', () {
      final d = fx['active_sessions'] as Map<String, dynamic>;
      expect(d['sessions'], isA<List>());
    });
  });

  test('academic_record يحمل periods والمعدل التراكمي', () {
    final d = fx['academic_record'] as Map<String, dynamic>;
    expect(d['periods'], isA<List>());
    final periods = (d['periods'] as List).cast<Map<String, dynamic>>();
    if (periods.isEmpty) return;
    // شاشة العلامات النهائية تبني على هذين المفتاحين.
    expect(periods.first.containsKey('subjects'), isTrue);
    expect(
      periods.first['academic_term'] ?? periods.first['academic_year'],
      isNotNull,
    );
  });

  group('gradebook.term_grades — علامات الفصل', () {
    test('كل مادة تحمل مكوّنات العلامة، لا معدّلاً وحده', () {
      final subject =
          ((fx['term_grades'] as Map)['subjects'] as List).first as Map;
      final components = subject['components'] as List;
      expect(components, isNotEmpty, reason: 'بلا مكوّنات لا تفصيل يُعرض');
      final m = components.first as Map;
      // الحقول التي تبني عليها بطاقة العلامة.
      for (final key in [
        'component_name',
        'component_type',
        'type_label',
        'score',
        'max_score',
        'weight',
        'percentage',
        'is_bonus',
        'grade',
        'label',
      ]) {
        expect(m.containsKey(key), isTrue, reason: 'مفقود: $key');
      }
    });

    test('overall_grade غلاف وليس نصاً', () {
      // قراءته كنصّ كانت تُسقط الشاشة عند كل فصل معتمَد.
      final g = (fx['term_grades'] as Map)['overall_grade'];
      expect(g, isA<Map>());
      expect((g as Map)['grade'], isA<String>());
      expect(g['label'], isA<String>());
    });

    test('رموز التقدير كلها معروفة للتطبيق', () {
      const known = {'A+', 'A', 'B+', 'B', 'C+', 'C', 'D', 'F'};
      final subject =
          ((fx['term_grades'] as Map)['subjects'] as List).first as Map;
      for (final m in subject['components'] as List) {
        expect(known, contains((m as Map)['grade']));
      }
    });

    test('المادة تحمل متوسط الشعبة والصف', () {
      final subject =
          ((fx['term_grades'] as Map)['subjects'] as List).first as Map;
      expect(subject.containsKey('section_average'), isTrue);
      expect(subject.containsKey('grade_average'), isTrue);
    });

    test('النشر مُصرَّح به، فلا نستنتجه', () {
      final g = fx['term_grades'] as Map;
      expect(g.containsKey('shows_overall'), isTrue);
      expect(g.containsKey('published'), isTrue);
    });
  });

  group('academics.class_students', () {
    test('يردّ قائمة مجرّدة لا غلافاً', () {
      // الشكل السابق (غلاف فيه students) كان يُفرغ روستر الشعبة دائماً.
      expect(fx['class_students'], isA<List>());
      final r = RosterStudent.fromJson(
        (fx['class_students'] as List).first as Map<String, dynamic>,
      );
      expect(r.id, isNotEmpty);
      expect(r.name, isNotEmpty);
    });
  });

  group('community', () {
    test('المنشور يحمل عدّادات الخادم وأعلام الصلاحية', () {
      final post = CommunityPost.fromJson(
        (fx['community_post'] as Map).cast<String, dynamic>(),
      );
      expect(post.id, isNotEmpty);
      // like_count/comment_count وليس likes/comments.
      expect(post.likes, greaterThanOrEqualTo(0));
      expect(post.comments, greaterThanOrEqualTo(0));
      final raw = fx['community_post'] as Map;
      expect(raw.containsKey('can_edit'), isTrue);
      expect(raw.containsKey('allow_comments'), isTrue);
    });

    test('التعليقات تحمل قرار الخادم لكل تعليق', () {
      final comments = (fx['community_post'] as Map)['comments'] as List;
      for (final c in comments) {
        expect((c as Map).containsKey('can_delete'), isTrue);
        expect(c.containsKey('can_hide'), isTrue);
      }
    });
  });

  group('print_requests', () {
    test('الحالات والأنواع تأتي من الخادم', () {
      final d = fx['print_requests'] as Map;
      expect(d['statuses'], isA<List>());
      expect(d['types'], isA<List>());
      // لا نُضمّن جداولها في التطبيق، فلا بد أن يرسلها.
      expect(d['statuses'], isNotEmpty);
      expect(d['types'], isNotEmpty);
    });
  });

  group('evaluations.student_evaluations', () {
    test('التقييم يحمل بنوده مجمّعة بمجالاتها', () {
      final e = StudentEvaluation.fromJson(
        ((fx['student_evaluations'] as Map)['entries'] as List).first
            as Map<String, dynamic>,
      );
      expect(e.answers, isNotEmpty, reason: 'بلا بنود لا يبقى إلا رقم');
      // النسبة وحدها لا تكفي: البنود هي الرسالة.
      expect(e.byCategory.keys, isNotEmpty);
      final a = e.answers.first;
      expect(a.category, isNotEmpty);
      expect(a.item, isNotEmpty);
      expect(a.value, isNotEmpty, reason: 'التقدير نصّ لا رقم');
    });

    test('الأسرة لا يصلها إلا المنشور', () {
      for (final raw in (fx['student_evaluations'] as Map)['entries'] as List) {
        expect((raw as Map)['is_published'], isTrue);
      }
    });
  });

  group('comparison.overall_comparison', () {
    test('المواد مرتّبة من الأضعف — الترتيب هو الرسالة', () {
      final subjects = ((fx['overall_comparison'] as Map)['subjects'] as List)
          .map((e) => SubjectComparison.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(subjects.length, greaterThan(1));
      final percents = subjects.map((x) => x.studentPercent).toList();
      final sorted = [...percents]..sort();
      expect(
        percents,
        equals(sorted),
        reason: 'لا نُعِد ترتيب ما رتّبه الخادم',
      );
    });

    test('المادة تحمل النطاق ونبرته جاهزين', () {
      final raw =
          ((fx['overall_comparison'] as Map)['subjects'] as List).first as Map;
      expect(raw['band_label'], isA<String>());
      expect(raw['tone'], isA<String>());
      expect(raw.containsKey('class_average'), isTrue);
    });

    test('عيّنة قاصرة تعني لا مقارنة', () {
      // `class_average = null` هو الإشارة، ولا يُرسم عندها شيء.
      final c = SubjectComparison.fromJson(const {
        'course': 'x',
        'student_percent': 80,
        'class_average': null,
        'band_label': 'لا توجد مقارنة كافية',
      });
      expect(c.comparable, isFalse);
    });
  });

  group('assignments — صفّ التسليم لم يعد يعني التسليم', () {
    test('Viewed اطّلاع لا تسليم', () {
      final m = MySubmission.fromJson(const {
        'id': 'x',
        'status_raw': 'Viewed',
        'score': 0.0,
      });
      expect(m.didSubmit, isFalse);
      expect(m.seenNotDone, isTrue);
      // صفر مخزَّن لا يعني علامة مرصودة.
      expect(m.isGraded, isFalse);
      expect(m.effectiveScore, isNull);
    });

    test('Submitted تسليم بلا علامة', () {
      final m = MySubmission.fromJson(const {
        'id': 'x',
        'status_raw': 'Submitted',
        'score': 0.0,
      });
      expect(m.didSubmit, isTrue);
      expect(m.isGraded, isFalse);
      expect(m.effectiveScore, isNull, reason: 'صفر Frappe ليس علامة');
    });

    test('Graded علامة مرصودة ولو كانت صفراً', () {
      final m = MySubmission.fromJson(const {
        'id': 'x',
        'status_raw': 'Graded',
        'score': 0.0,
      });
      expect(m.isGraded, isTrue);
      expect(m.effectiveScore, 0.0);
    });

    test('الصف الغائب يعني لم يُسلّم', () {
      final row = AssignmentRow.fromJson(const {
        'id': 'a',
        'title': 't',
        'submitted': 9,
        'total': 12,
      });
      // 9 عدّاد الشعبة، لا حالة هذا الطالب.
      expect(row.hasSubmitted, isFalse);
      expect(row.score, isNull);
    });
  });

  group('mail — الرد والجدولة', () {
    test('الرسالة تحمل no_reply و scheduled_for', () {
      final raw =
          ((fx['mail_message_fields'] as Map)['messages'] as List).first
              as Map<String, dynamic>;
      expect(raw.containsKey('no_reply'), isTrue);
      expect(raw.containsKey('is_scheduled'), isTrue);
      expect(raw.containsKey('copy_guardians'), isTrue);
      final m = MailMessage.fromJson(raw);
      expect(m.canReply, isTrue);
    });

    test('no_reply يمنع الرد', () {
      final m = MailMessage.fromJson(const {
        'id': 'x',
        'thread': 'x',
        'sender': 'a',
        'sender_name': 'A',
        'sent_on': '',
        'no_reply': true,
      });
      expect(m.canReply, isFalse);
    });

    test('مجلد المجدولة موجود', () {
      final keys = ((fx['mail_folders'] as Map)['folders'] as List)
          .map((f) => (f as Map)['key'])
          .toList();
      expect(keys, contains('scheduled'));
    });
  });

  group('appointments.staff_directory', () {
    test('has_hours يقرّر إمكان الحجز', () {
      final staff = ((fx['appointment_staff'] as Map)['staff'] as List)
          .map((e) => StaffMember.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(staff, isNotEmpty);
      for (final m in staff) {
        expect(m.user, isNotEmpty);
      }
      // من لم يحدّد ساعات لا يُحجز معه — نقولها قبل فتح أسبوع فارغ.
      expect(staff.map((m) => m.hasHours), isNotEmpty);
    });
  });
}
