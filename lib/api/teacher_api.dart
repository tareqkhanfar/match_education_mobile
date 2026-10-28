import 'dart:convert';

import '../models/json.dart';
import '../models/period.dart';
import 'api.dart';

/// نداءات الخادم الخاصة بعمل المعلّم (وما يشاركه فيه الطاقم).
///
/// امتدادٌ على [Api] لا ملفّ منفصل الحالة: الجلسة والعميل واحد، وهذا يبقي
/// `api.dart` مقروءاً بعد أن تضاعفت النداءات. أسماء الدوال تطابق دوال
/// `match_schools.api` على الخادم كما يستدعيها الويب تماماً — الحمولات
/// منسوخة من `src/lib/api/hooks.ts` لا مُعاد اختراعها.
///
/// الردود تُعاد خرائط (`Map`) وتُقرأ في الشاشات عبر `models/json.dart`، لأن
/// أشكالها كثيرة ومتغيّرة، والتحويل الصارم فيها كان أكثر مصادر الانهيار.
extension TeacherApi on Api {
  Future<Map<String, dynamic>> _getMap(
    String method, [
    Map<String, dynamic> params = const {},
  ]) async => asMap(await client.get<dynamic>(method, _clean(params)));

  Future<List<Map<String, dynamic>>> _getList(
    String method, [
    Map<String, dynamic> params = const {},
    String? key,
  ]) async {
    final data = await client.get<dynamic>(method, _clean(params));
    if (data is List) return asMaps(data);
    if (key != null && data is Map) return asMaps(data[key]);
    return const [];
  }

  Future<Map<String, dynamic>> _post(
    String method, [
    Map<String, dynamic> body = const {},
  ]) async => asMap(await client.post<dynamic>(method, _clean(body)));

  /// الحقول الفارغة لا تُرسَل: الخادم يفرّق بين «لم يُرسَل» و«فارغ».
  static Map<String, dynamic> _clean(Map<String, dynamic> params) => {
    for (final e in params.entries)
      if (e.value != null) e.key: e.value,
  };

  // ------------------------------------------------------------- الفترة

  Future<PeriodContext> academicContext() async =>
      PeriodContext.fromJson(await _getMap('academic_context.get_context'));

  Future<void> setPeriod({String? academicYear, String? academicTerm}) => _post(
    'academic_context.set_period',
    {'academic_year': academicYear, 'academic_term': academicTerm},
  );

  // ----------------------------------------------------------- صفوفي وموادي

  /// شعب المعلّم في الفترة الحالية، ومع كل شعبة المواد التي يدرّسها فيها
  /// (`taught_subjects`) — مصدر اختيار «الشعبة والمادة» في كل شاشاته.
  Future<List<Map<String, dynamic>>> teacherClasses() =>
      _getList('academics.list_classes', const {}, 'items');

  /// مواد شعبة، لمن لا يُرجع له الخادم `taught_subjects`.
  Future<List<Map<String, dynamic>>> subjectsOf(String studentGroup) =>
      _getList('academics.list_subjects', {
        'student_group': studentGroup,
      }, 'items');

  // ----------------------------------------------------------- خطة التقييم

  Future<Map<String, dynamic>> quarters() =>
      _getMap('assessment_plan.get_quarters');

  Future<Map<String, dynamic>> assessmentPlan(
    String course, {
    String? program,
  }) => _getMap('assessment_plan.get_plan', {
    'course': course,
    'program': program,
  });

  /// `categories`: `[{quarter, name, type, weight, children:[{name, maxScore}]}]`.
  Future<Map<String, dynamic>> saveAssessmentPlan({
    required String course,
    required List<Map<String, dynamic>> categories,
    double? termTotal,
    Map<String, double>? quarterTotals,
    double? certificateMax,
  }) => _post('assessment_plan.save_plan', {
    'course': course,
    'categories': categories,
    'term_total': ?termTotal,
    'quarter_totals': ?quarterTotals,
    'certificate_max': ?certificateMax,
  });

  /// `{templates: [{id, name, termTotal, certificateMax, categories, …}]}`.
  Future<Map<String, dynamic>> planTemplates() =>
      _getMap('assessment_plan.list_plan_templates');

  /// A template with `applied`: its categories fitted to this term's quarters
  /// (`{categories, problems, notes, termTotal, certificateMax}`).
  Future<Map<String, dynamic>> planTemplate(String template) =>
      _getMap('assessment_plan.get_plan_template', {'template': template});

  // ----------------------------------------------------------- رصد العلامات

  Future<Map<String, dynamic>> entrySheet(String studentGroup, String course) =>
      _getMap('gradebook.get_entry_sheet', {
        'student_group': studentGroup,
        'course': course,
      });

  /// يحفظ الأعمدة المعدّلة دفعة واحدة. `columns`:
  /// `[{component_name, component_type, max_score, weight, marks:[{student, score}]}]`.
  Future<Map<String, dynamic>> saveMarksGrid({
    required String studentGroup,
    required String course,
    String? academicTerm,
    required List<Map<String, dynamic>> columns,
  }) => _post('gradebook.save_grid', {
    'payload': {
      'student_group': studentGroup,
      'course': course,
      'academic_term': academicTerm,
      'columns': columns,
    },
  });

  Future<Map<String, dynamic>> publishComponent({
    required String studentGroup,
    required String course,
    required String componentName,
    String? academicTerm,
    required bool published,
  }) => _post('gradebook.publish_component', {
    'student_group': studentGroup,
    'course': course,
    'component_name': componentName,
    'academic_term': academicTerm,
    'published': published ? 1 : 0,
  });

  /// موعد ظهور علامات مكوّن للأهالي. `releaseOn` فارغ يلغي الموعد.
  Future<Map<String, dynamic>> scheduleRelease({
    required String studentGroup,
    required String course,
    required String componentName,
    String? releaseOn,
    String? academicTerm,
  }) => _post('grade_appeals.schedule_release', {
    'student_group': studentGroup,
    'course': course,
    'component_name': componentName,
    'release_on': releaseOn ?? '',
    'academic_term': academicTerm,
  });

  Future<Map<String, dynamic>> excludeColumn({
    required String studentGroup,
    required String course,
    required String componentName,
    required bool excluded,
    String? academicTerm,
  }) => _post('gradebook.exclude_column', {
    'student_group': studentGroup,
    'course': course,
    'component_name': componentName,
    'excluded': excluded ? 1 : 0,
    'academic_term': academicTerm,
  });

  /// رفع عمود أو خفضه: بنقاط ثابتة أو بنسبة.
  Future<Map<String, dynamic>> curveColumn({
    required String studentGroup,
    required String course,
    required String componentName,
    double? points,
    double? percent,
    String? academicTerm,
  }) => _post('gradebook.curve_column', {
    'student_group': studentGroup,
    'course': course,
    'component_name': componentName,
    'points': points,
    'percent': percent,
    'academic_term': academicTerm,
  });

  /// كيف يجمع التصنيف امتحاناته: `sum` | `average` | `best_n` | `worst_drop`.
  /// للشعبة المفتوحة وحدها: شعبة أخرى من المادة نفسها تبقى على طريقتها.
  Future<Map<String, dynamic>> setAggregation({
    required String studentGroup,
    required String course,
    required String componentName,
    required String mode,
    int n = 0,
    String? program,
  }) => _post('gradebook.set_aggregation', {
    'student_group': studentGroup,
    'course': course,
    'component_name': componentName,
    'mode': mode,
    'n': n,
    'program': program,
  });

  /// امتحان جديد تحت بند فيه امتحانات (لا أرباع ولا بنود) — من ورقة العلامات.
  Future<Map<String, dynamic>> addAssessment({
    required String studentGroup,
    required String course,
    required String parent,
    required String name,
    double? maxScore,
  }) => _post('gradebook.add_assessment', {
    'student_group': studentGroup,
    'course': course,
    'parent': parent,
    'name': name,
    'max_score': maxScore,
  });

  /// العلامة العظمى لامتحان داخل بند — حصّته من وزن البند. وزن البند نفسه لا
  /// يُعدَّل من هنا أبداً، والخادم يرفضه.
  Future<Map<String, dynamic>> setAssessmentMax({
    required String studentGroup,
    required String course,
    required String componentName,
    required double maxScore,
  }) => _post('gradebook.set_assessment_max', {
    'student_group': studentGroup,
    'course': course,
    'component_name': componentName,
    'max_score': maxScore,
  });

  Future<Map<String, dynamic>> classTermGrades(
    String studentGroup,
    String course,
  ) => _getMap('gradebook.class_term_grades', {
    'student_group': studentGroup,
    'course': course,
  });

  Future<Map<String, dynamic>> markChangeLog(
    String studentGroup,
    String course,
  ) => _getMap('grade_appeals.change_log', {
    'student_group': studentGroup,
    'course': course,
  });

  Future<Map<String, dynamic>> columnExams(
    String studentGroup,
    String course,
  ) => _getMap('gradebook.column_exams', {
    'student_group': studentGroup,
    'course': course,
  });

  Future<List<Map<String, dynamic>>> importableAssignments(
    String studentGroup,
    String course,
  ) => _getList('gradebook.importable_assignments', {
    'student_group': studentGroup,
    'course': course,
  }, 'items');

  Future<Map<String, dynamic>> importAssignment({
    required String assignment,
    String? componentName,
    double? weight,
  }) => _post('gradebook.import_assignment', {
    'assignment': assignment,
    'component_name': componentName,
    'weight': weight,
  });

  Future<Map<String, dynamic>> importAssignmentsCombined({
    required String studentGroup,
    required String course,
    required List<String> assignments,
    String? componentName,
    double? weight,
  }) => _post('gradebook.import_assignments_combined', {
    'student_group': studentGroup,
    'course': course,
    'assignments': assignments,
    'component_name': componentName,
    'weight': weight,
  });

  // ------------------------------------------------------------- الواجبات

  /// واجبات المعلّم (التي وضعها هو) مع تقدّم التسليم.
  Future<List<Map<String, dynamic>>> teacherAssignments({
    String? studentGroup,
    String? course,
  }) => _getList('assignments.list_assignments', {
    'student_group': studentGroup,
    'course': course,
  }, 'items');

  /// إنشاء واجب أو تعديله (`id` للتعديل). الحمولة كما يرسلها الويب.
  Future<Map<String, dynamic>> saveAssignment(Map<String, dynamic> payload) =>
      _post('assignments.save_assignment', {'payload': payload});

  /// رفع مرفق لواجب أو لحلّه؛ يعيد `{file_url, file_name, file_size}`.
  Future<Map<String, dynamic>> uploadAssignmentFile(String path) async =>
      asMap(await client.upload<dynamic>('assignments.upload_file', path));

  /// ورقة التصحيح: كل طالب وُضع له الواجب، سلّم أم لم يسلّم.
  Future<Map<String, dynamic>> gradingSheet(
    String assignment, {
    String? studentGroup,
  }) => _getMap('assignments.grading_sheet', {
    'assignment': assignment,
    'student_group': studentGroup,
  });

  /// `rows`: `{student: {score, teacher_note, feedback}}`.
  Future<Map<String, dynamic>> saveGrades(
    String assignment,
    Map<String, Map<String, dynamic>> rows,
  ) => _post('assignments.save_grades', {
    'payload': {'assignment': assignment, 'rows': rows},
  });

  Future<Map<String, dynamic>> publishSolution(
    String assignment, {
    required bool published,
  }) => _post('assignments.publish_solution', {
    'assignment': assignment,
    'published': published ? 1 : 0,
  });

  Future<Map<String, dynamic>> assignmentQuestionsFor(String assignment) =>
      _getMap('assignments.questions', {'assignment': assignment});

  Future<Map<String, dynamic>> answerAssignmentQuestion({
    required String question,
    required String answer,
    bool public = true,
  }) => _post('assignments.answer_question', {
    'question': question,
    'answer': answer,
    'is_public': public ? 1 : 0,
  });

  /// امتحانات خطة التقييم التي يمكن ترحيل علامات واجب إليها.
  Future<Map<String, dynamic>> planComponents(
    String studentGroup,
    String course,
  ) => _getMap('gradebook.plan_components', {
    'student_group': studentGroup,
    'course': course,
  });

  Future<Map<String, dynamic>> transferAssignmentMarks({
    required String assignment,
    required String componentName,
  }) => _post('gradebook.transfer_assignment_marks', {
    'assignment': assignment,
    'component_name': componentName,
  });

  /// حلّ الواجب كما حفظه المعلّم (للطاقم يُعاد وإن لم يُنشر بعد).
  Future<Map<String, dynamic>> solutionForEdit(String assignment) =>
      _getMap('assignments.solution', {'assignment': assignment});

  // ------------------------------------------------------------ الاختبارات

  Future<List<Map<String, dynamic>>> teacherQuizzes() =>
      _getList('quizzes.list_quizzes', {'page_size': 100}, 'items');

  Future<Map<String, dynamic>> quizDetail(String quiz) =>
      _getMap('quizzes.get_quiz', {'quiz': quiz});

  /// إنشاء اختبار أو تعديله (`id` للتعديل). الأسئلة:
  /// `[{question_text, question_type, marks, option_a..d, correct_answer, explanation}]`.
  Future<Map<String, dynamic>> saveQuiz(Map<String, dynamic> payload) =>
      _post('quizzes.save_quiz', {'payload': payload});

  Future<Map<String, dynamic>> quizResults(String quiz) =>
      _getMap('quizzes.quiz_results', {'quiz': quiz});

  Future<Map<String, dynamic>> quizAttempt(String attempt) =>
      _getMap('quizzes.get_attempt', {'attempt': attempt});

  /// تصحيح يدوي لأسئلة الإجابة القصيرة: `[{idx, marks_awarded}]`.
  Future<Map<String, dynamic>> reviewAttempt(
    String attempt,
    List<Map<String, dynamic>> marks,
  ) => _post('quizzes.review_attempt', {'attempt': attempt, 'marks': marks});

  // ------------------------------------------------------------ الامتحانات

  /// الشعب (مع عدد طلابها) والمواد التي يدرّسها المعلّم والقاعات وأنواع
  /// الامتحانات — كل ما يحتاجه نموذج الجدولة.
  Future<Map<String, dynamic>> examFormOptions() =>
      _getMap('exams.form_options');

  /// أسبوع الشعبة حصةً حصة: درسها، وامتحاناتها، وامتحانات طلابها مع شعب
  /// أخرى، والعطل — لاختيار موعد الامتحان من الجدول.
  Future<Map<String, dynamic>> examAvailability({
    required String studentGroup,
    required String weekStart,
    String? exam,
  }) => _getMap('exams.availability', {
    'student_group': studentGroup,
    'week_start': weekStart,
    'exam': exam,
  });

  /// من لديه من طلاب الشعبة امتحان آخر في ذلك اليوم، وهل اليوم عطلة.
  Future<Map<String, dynamic>> examConflicts({
    required String studentGroup,
    required String date,
    String? fromTime,
    String? toTime,
    String? exam,
  }) => _getMap('exams.check_conflicts', {
    'student_group': studentGroup,
    'schedule_date': date,
    'from_time': fromTime,
    'to_time': toTime,
    'exam': exam,
  });

  /// جدولة امتحان أو تعديله (`id` للتعديل). إن كان لبعض الطلاب امتحان آخر
  /// في اليوم نفسه يرفض الخادم الحفظ الأول ويعيد الجدول في
  /// `ApiError.data = {conflicts, needs_confirmation}`، ويُعاد الإرسال مع
  /// `acknowledge_conflicts: 1` للمتابعة رغم ذلك.
  Future<Map<String, dynamic>> saveExam(Map<String, dynamic> payload) =>
      _post('exams.save_exam', {'payload': payload});

  Future<void> deleteExam(String exam) =>
      _post('exams.delete_exam', {'exam': exam});

  // ------------------------------------------------------------ دفتر الحصص

  /// حصص يوم واحد (للمعلّم: حصصه) وأيّها وُثّق: `{date, day, slots, logged}`.
  Future<Map<String, dynamic>> daySlots({String? studentGroup, String? date}) =>
      _getMap('class_log.day_slots', {
        'student_group': studentGroup,
        'date': date,
      });

  /// سجلات الحصص كما يعيدها الخادم للطاقم (مع الملاحظات الداخلية وحالة النشر).
  Future<List<Map<String, dynamic>>> staffClassLogs({
    String? studentGroup,
    String? fromDate,
    String? toDate,
  }) => _getList('class_log.list_logs', {
    'student_group': studentGroup,
    'from_date': fromDate,
    'to_date': toDate,
  }, 'logs');

  Future<Map<String, dynamic>> staffClassLog(String log) =>
      _getMap('class_log.get_log', {'log': log});

  /// توثيق حصة أو تعديل توثيقها (`log` للتعديل، `timetable_slot` من جدول اليوم).
  Future<Map<String, dynamic>> saveClassLog(Map<String, dynamic> payload) =>
      _post('class_log.save_log', {'payload': payload});

  Future<void> deleteClassLog(String log) =>
      _post('class_log.delete_log', {'log': log});

  Future<Map<String, dynamic>> uploadClassLogFile(String path) async =>
      asMap(await client.upload<dynamic>('class_log.upload_attachment', path));

  // ------------------------------------------------------------ تحضير الدروس

  /// `{course_schedule, title, objectives, content, homework, resources, notes, is_published}`.
  Future<Map<String, dynamic>> saveLessonPlan(Map<String, dynamic> payload) =>
      _post('lesson_plans.save_lesson_plan', {'payload': payload});

  /// حصص المادة نفسها للمعلّم نفسه في شعبه الأخرى، خلال أسبوع من الحصة.
  Future<List<Map<String, dynamic>>> lessonPlanCopyTargets(
    String courseSchedule,
  ) async => asMap(
    await client.get<dynamic>('lesson_plans.copy_targets', {
      'course_schedule': courseSchedule,
    }),
  ).objs('lessons');

  /// `{copied, skipped}` — حصةٌ لها تحضير خاص تُترك ما لم يُطلب الاستبدال.
  Future<Map<String, dynamic>> copyLessonPlan(
    String source,
    List<String> targets, {
    bool overwrite = false,
  }) => _post('lesson_plans.copy_lesson_plan', {
    'source': source,
    'targets': jsonEncode(targets),
    'overwrite': overwrite ? 1 : 0,
  });

  Future<void> deleteLessonPlan(String courseSchedule) => _post(
    'lesson_plans.delete_lesson_plan',
    {'course_schedule': courseSchedule},
  );

  // ---------------------------------------------------------------- الحضور

  /// شعب المستخدم مع عدد طلابها (للمعلّم: شعبه؛ للإدارة: الكل).
  Future<List<Map<String, dynamic>>> attendanceGroups() =>
      _getList('attendance.my_groups');

  /// كشف يوم لشعبة: `{students: [{student, student_name, status, reason}], marked, total}`.
  Future<Map<String, dynamic>> attendanceSheet(
    String studentGroup,
    String date,
  ) => _getMap('attendance.get_group_sheet', {
    'student_group': studentGroup,
    'date': date,
  });

  /// يحفظ ما تغيّر فقط: `[{student, status, reason}]`. السجل معتمد، فإرسال
  /// الصف كاملاً لتصحيح طالب كان يلغي سجلات الجميع ويعيد إنشاءها.
  Future<Map<String, dynamic>> saveAttendance(
    String studentGroup,
    String date,
    List<Map<String, String>> entries,
  ) => _post('attendance.mark_attendance', {
    'student_group': studentGroup,
    'date': date,
    'entries': entries,
  });

  /// تقرير الشعبة: `{summary, rows (لكل يوم), chronic_absentees}`.
  Future<Map<String, dynamic>> groupAttendanceReport(String studentGroup) =>
      _getMap('attendance.attendance_report', {'student_group': studentGroup});

  /// أيام العطل القادمة: `{holidays: [{date, reason}]}`.
  Future<Map<String, dynamic>> upcomingHolidays([int days = 365]) =>
      _getMap('academic_context.upcoming_holidays', {'days': '$days'});

  // ------------------------------------------- نماذج التقييم الدورية

  /// النماذج والشعب (بموادّها) التي يعمل فيها المستخدم: المعلم مواده وشعبته
  /// التي هو مربيها، والإدارة كل الشعب.
  Future<Map<String, dynamic>> periodicOptions() =>
      _getMap('periodic_evaluations.options');

  /// شعبة أمام نموذج في فترة: طلابها ومعايير المادة (أو حقول مربي الصف).
  Future<Map<String, dynamic>> periodicSheet({
    required String form,
    required String period,
    required String studentGroup,
    required String scope,
    String? course,
  }) => _getMap('periodic_evaluations.sheet', {
    'form': form,
    'period': period,
    'student_group': studentGroup,
    'scope': scope,
    'course': scope == 'subject' ? course : null,
  });

  Future<Map<String, dynamic>> savePeriodicSheet({
    required String form,
    required String period,
    required String studentGroup,
    required String scope,
    String? course,
    required Map<String, Map<String, dynamic>> rows,
  }) => _post('periodic_evaluations.save_sheet', {
    'payload': {
      'form': form,
      'period': period,
      'student_group': studentGroup,
      'scope': scope,
      if (scope == 'subject') 'course': course,
      'rows': rows,
    },
  });

  /// كل ما أدخله معلمو الشعبة في الفترة، وما ينقص — للإدارة.
  Future<Map<String, dynamic>> periodicOverview({
    required String form,
    required String period,
    required String studentGroup,
  }) => _getMap('periodic_evaluations.overview', {
    'form': form,
    'period': period,
    'student_group': studentGroup,
  });

  /// تقرير الطالب (أو طلاب الشعبة كلهم) كما يُطبع — صفحة لكل طالب.
  Future<Map<String, dynamic>> periodicCards({
    required String form,
    required String period,
    required String studentGroup,
    List<String> students = const [],
  }) => _getMap('periodic_evaluations.print_cards', {
    'form': form,
    'period': period,
    'student_group': studentGroup,
    if (students.isNotEmpty) 'students': jsonEncode(students),
  });

  /// يفتح فترة واحدة للمعلمين، أو يغلق الإدخال (فترة فارغة) — للإدارة.
  Future<Map<String, dynamic>> setPeriodicOpenPeriod({
    required String form,
    required String period,
  }) => _post('periodic_evaluations.set_open_period', {
    'form': form,
    'period': period,
  });

  /// الخطة الأسبوعية للشعبة كما تُطبع: المواد × أيام الأسبوع، وفي كل خانة
  /// تحضير الحصة. التاريخ الهجري يُترك للكتابة باليد إن لم يُرسَل.
  Future<Map<String, dynamic>> weeklyPlan({
    required String studentGroup,
    required String weekStart,
  }) => _getMap('weekly_plan.weekly_plan', {
    'student_group': studentGroup,
    'week_start': weekStart,
  });
}
