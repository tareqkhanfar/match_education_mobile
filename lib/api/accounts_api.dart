import 'dart:convert';

import '../models/json.dart';
import 'api.dart';

/// حسابات الدخول وملفات السكرتارية — للإدارة.
///
/// كلمة المرور لا تُقرأ من الخادم إلا لحظة إصدارها: كل نداء هنا يعيدها مرة
/// واحدة، والشاشة تعرضها وتنزّل ملفها ثم لا تحفظها.
extension AccountsApi on Api {
  /// `{hasAccount, account: {user, username, name, enabled, lastLogin,
  /// mustChange}}` لسجلّ شخص (Student / Instructor / Guardian / MS Staff Member).
  Future<Map<String, dynamic>> accountFor(String doctype, String name) async =>
      asMap(
        await client.get<dynamic>('credentials.account_for', {
          'doctype': doctype,
          'name': name,
        }),
      );

  /// ينشئ الحساب ويعيد `{credentials: {username, password, …}}`.
  Future<Map<String, dynamic>> issueAccount(
    String doctype,
    String name,
  ) async => asMap(
    await client.post<dynamic>('credentials.issue_account', {
      'doctype': doctype,
      'name': name,
    }),
  );

  Future<Map<String, dynamic>> resetAccountPassword(
    String doctype,
    String name,
  ) async => asMap(
    await client.post<dynamic>('credentials.reset_account_password', {
      'doctype': doctype,
      'name': name,
    }),
  );

  /// `{people: [{id, name, hint, hasAccount}], groups: [{id, label}], noun,
  /// nounPlural}` — مَن يمكن إصدار حسابات لهم، مضيَّقاً بشعبة للطلاب والأهالي.
  Future<Map<String, dynamic>> accountCandidates(
    String doctype, {
    String? group,
  }) async => asMap(
    await client.get<dynamic>('credentials.account_candidates', {
      'doctype': doctype,
      'group': ?group,
    }),
  );

  /// `{rows, created, reset, skipped, file (base64 xlsx), filename}`.
  Future<Map<String, dynamic>> issueAccounts(
    String doctype,
    List<String> names, {
    required String mode,
  }) async => asMap(
    await client.post<dynamic>('credentials.issue_accounts', {
      'doctype': doctype,
      'names': jsonEncode(names),
      'mode': mode,
    }),
  );

  // --------------------------------------------------------------- السكرتارية

  Future<List<Map<String, dynamic>>> staffList() async =>
      asMap(await client.get<dynamic>('staff.list_staff')).objs('staff');

  Future<Map<String, dynamic>> staffMember(String name) async => asMap(
    asMap(
      await client.get<dynamic>('staff.get_staff', {'name': name}),
    )['staff'],
  );

  /// `{staff, credentials}` — `credentials` حين طُلب إنشاء الحساب مع الملف.
  Future<Map<String, dynamic>> saveStaff(Map<String, dynamic> payload) async =>
      asMap(
        await client.post<dynamic>('staff.save_staff', {'payload': payload}),
      );

  Future<void> deleteStaff(String name) =>
      client.post<dynamic>('staff.delete_staff', {'name': name});

  // ------------------------------------------------------- اعتماد النتائج

  /// `{rows: [{student_group, name, expected, submitted, approved, published,
  /// returned, ready, is_published, subjects: [{id, course, status,
  /// status_label, instructor, submitted_on, reopened_on, reopen_reason,
  /// changed_count}]}], academic_term}`.
  Future<Map<String, dynamic>> termOverview() async =>
      asMap(await client.get<dynamic>('gradeflow.term_overview'));

  Future<Map<String, dynamic>> reviewTerm(
    String submission,
    String action, {
    String? notes,
  }) async => asMap(
    await client.post<dynamic>('gradeflow.review_term', {
      'submission': submission,
      'action': action,
      'notes': ?notes,
    }),
  );

  Future<Map<String, dynamic>> publishTerm(
    String studentGroup, {
    bool force = false,
  }) async => asMap(
    await client.post<dynamic>('gradeflow.publish_term', {
      'student_group': studentGroup,
      if (force) 'force': 1,
    }),
  );

  Future<Map<String, dynamic>> unpublishTerm(
    String studentGroup,
    String reason,
  ) async => asMap(
    await client.post<dynamic>('gradeflow.unpublish_term', {
      'student_group': studentGroup,
      'reason': reason,
    }),
  );

  Future<Map<String, dynamic>> reopenForAppeal(
    String studentGroup,
    String course,
    String reason,
  ) async => asMap(
    await client.post<dynamic>('grade_appeals.reopen_for_appeal', {
      'student_group': studentGroup,
      'course': course,
      'reason': reason,
    }),
  );

  // ------------------------------------------------------------- الاستبيانات

  Future<Map<String, dynamic>> surveyForEdit(String survey) async => asMap(
    await client.get<dynamic>('surveys.get_survey', {'survey': survey}),
  );

  Future<Map<String, dynamic>> saveSurvey(Map<String, dynamic> payload) async =>
      asMap(
        await client.post<dynamic>('surveys.save_survey', {'payload': payload}),
      );

  Future<Map<String, dynamic>> deleteSurvey(String survey) async => asMap(
    await client.post<dynamic>('surveys.delete_survey', {'survey': survey}),
  );

  /// `{survey, summary: {responses, by_role}, questions: [{question, type,
  /// answered, average, scale_max, distribution, options, responses}]}`.
  Future<Map<String, dynamic>> surveyResults(String survey) async => asMap(
    await client.get<dynamic>('surveys.survey_results', {'survey': survey}),
  );

  // ------------------------------------------------------------------ العطل

  Future<Map<String, dynamic>> saveHoliday({
    required String date,
    required String description,
    String? holiday,
  }) async => asMap(
    await client.post<dynamic>('academic_context.save_holiday', {
      'date': date,
      'description': description,
      'holiday': ?holiday,
    }),
  );

  Future<Map<String, dynamic>> deleteHoliday(String holiday) async => asMap(
    await client.post<dynamic>('academic_context.delete_holiday', {
      'holiday': holiday,
    }),
  );

  // ----------------------------------------------------------------- المكتبة

  Future<Map<String, dynamic>> saveBook(Map<String, dynamic> payload) async =>
      asMap(
        await client.post<dynamic>('resources.save_book', {'payload': payload}),
      );

  Future<Map<String, dynamic>> deleteBook(String book) async => asMap(
    await client.post<dynamic>('resources.delete_book', {'book': book}),
  );

  Future<Map<String, dynamic>> issueBook({
    required String book,
    required String student,
    String? dueDate,
  }) async => asMap(
    await client.post<dynamic>('resources.issue_book', {
      'payload': {'book': book, 'student': student, 'due_date': ?dueDate},
    }),
  );

  Future<Map<String, dynamic>> returnBook(
    String loan, {
    String status = 'Returned',
  }) async => asMap(
    await client.post<dynamic>('resources.return_book', {
      'loan': loan,
      'status': status,
    }),
  );

  // ------------------------------------------------------------------ النقل

  /// Routes as the server sends them (with `stops`, `monthly_fee`, `active`).
  Future<List<Map<String, dynamic>>> routesRaw() async {
    final data = await client.get<dynamic>('resources.list_routes');
    return asMaps(data is Map ? data['items'] : data);
  }

  Future<Map<String, dynamic>> transportAssignmentsRaw({int page = 1}) async =>
      asMap(
        await client.get<dynamic>('resources.list_transport_assignments', {
          'page': page,
        }),
      );

  Future<Map<String, dynamic>> saveRoute(Map<String, dynamic> payload) async =>
      asMap(
        await client.post<dynamic>('resources.save_route', {
          'payload': payload,
        }),
      );

  Future<Map<String, dynamic>> deleteRoute(String route) async => asMap(
    await client.post<dynamic>('resources.delete_route', {'route': route}),
  );

  Future<Map<String, dynamic>> saveTransportAssignment(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('resources.save_transport_assignment', {
      'payload': payload,
    }),
  );

  Future<Map<String, dynamic>> deleteTransportAssignment(String id) async =>
      asMap(
        await client.post<dynamic>('resources.delete_transport_assignment', {
          'assignment': id,
        }),
      );

  // --------------------------------------------------------------- التنبيهات

  Future<List<Map<String, dynamic>>> alertRules() async =>
      asMaps(await client.get<dynamic>('alerts.list_rules'));

  Future<Map<String, dynamic>> alertRule(String rule) async =>
      asMap(await client.get<dynamic>('alerts.get_rule', {'rule': rule}));

  Future<Map<String, dynamic>> alertRuleOptions() async =>
      asMap(await client.get<dynamic>('alerts.rule_options'));

  Future<Map<String, dynamic>> saveAlertRule(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('alerts.save_rule', {'payload': payload}),
  );

  Future<Map<String, dynamic>> deleteAlertRule(String rule) async =>
      asMap(await client.post<dynamic>('alerts.delete_rule', {'rule': rule}));

  Future<Map<String, dynamic>> runAlertRules({String? rule}) async =>
      asMap(await client.post<dynamic>('alerts.run_rules', {'rule': ?rule}));

  /// `{matched, sample…}` — how many pupils a draft rule would catch.
  Future<Map<String, dynamic>> previewAlertRule(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('alerts.preview_rule', {'payload': payload}),
  );

  Future<Map<String, dynamic>> resolveAlert(
    String alert, {
    String? notes,
    bool dismiss = false,
  }) async => asMap(
    await client.post<dynamic>('alerts.resolve_alert', {
      'alert': alert,
      'notes': ?notes,
      if (dismiss) 'dismiss': 1,
    }),
  );

  // ------------------------------------------------------------------ الصحة

  Future<Map<String, dynamic>> saveHealthRecord(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('wellbeing.save_health_record', {
      'payload': payload,
    }),
  );

  Future<Map<String, dynamic>> saveHealthVisit(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('wellbeing.save_health_visit', {
      'payload': payload,
    }),
  );

  Future<Map<String, dynamic>> deleteHealthVisit(String visit) async => asMap(
    await client.post<dynamic>('wellbeing.delete_health_visit', {
      'visit': visit,
    }),
  );

  // ------------------------------------------------ محرر السجلات (طالب/ولي/معلم)

  /// `{doctype, name, sections: [{label, fields: [{fieldname, label,
  /// fieldtype, options, reqd, editable, value, display}]}], tables}`.
  Future<Map<String, dynamic>> recordFields(
    String doctype,
    String name,
  ) async => asMap(
    await client.get<dynamic>('records.record_fields', {
      'doctype': doctype,
      'name': name,
    }),
  );

  Future<Map<String, dynamic>> saveRecordFields(
    String doctype,
    String name,
    Map<String, dynamic> values,
  ) async => asMap(
    await client.post<dynamic>('records.save_record_fields', {
      'doctype': doctype,
      'name': name,
      'values': jsonEncode(values),
    }),
  );

  /// Choices for one Link field: `[{value, label}]`.
  Future<List<Map<String, dynamic>>> linkOptions(
    String doctype,
    String fieldname,
    String txt,
  ) async => asMaps(
    await client.get<dynamic>('records.link_options', {
      'doctype': doctype,
      'fieldname': fieldname,
      'txt': txt,
    }),
  );

  // ------------------------------------------------------------------ الشعب

  Future<Map<String, dynamic>> saveClass(Map<String, dynamic> payload) async =>
      asMap(
        await client.post<dynamic>('academics.save_class', {
          'payload': payload,
        }),
      );

  Future<Map<String, dynamic>> deleteClass(String group) async => asMap(
    await client.post<dynamic>('academics.delete_class', {
      'student_group': group,
    }),
  );

  /// Replaces the section's whole list of pupils.
  Future<Map<String, dynamic>> setClassStudents(
    String group,
    List<String> students,
  ) async => asMap(
    await client.post<dynamic>('academics.set_class_students', {
      'student_group': group,
      'students': jsonEncode(students),
    }),
  );

  // ------------------------------------------------------------ طلبات الالتحاق

  Future<Map<String, dynamic>> applicantFormOptions() async =>
      asMap(await client.get<dynamic>('admissions.form_options'));

  Future<Map<String, dynamic>> saveApplicant(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('admissions.save_applicant', {
      'payload': payload,
    }),
  );

  Future<Map<String, dynamic>> deleteApplicant(String applicant) async => asMap(
    await client.post<dynamic>('admissions.delete_applicant', {
      'applicant': applicant,
    }),
  );

  // ----------------------------------------------------------- التسجيل الدراسي

  Future<Map<String, dynamic>> enrollmentFormOptions({String? program}) async =>
      asMap(
        await client.get<dynamic>('enrollment.form_options', {
          'program': ?program,
        }),
      );

  Future<Map<String, dynamic>> saveEnrollment(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('enrollment.save_enrollment', {
      'payload': payload,
    }),
  );

  Future<Map<String, dynamic>> submitEnrollment(String id) async => asMap(
    await client.post<dynamic>('enrollment.submit_enrollment', {
      'enrollment': id,
    }),
  );

  Future<Map<String, dynamic>> cancelEnrollment(String id) async => asMap(
    await client.post<dynamic>('enrollment.cancel_enrollment', {
      'enrollment': id,
    }),
  );

  // ----------------------------------------------------------------- الترفيع

  Future<Map<String, dynamic>> promotionOptions() async =>
      asMap(await client.get<dynamic>('promotion.options'));

  Future<Map<String, dynamic>> promotionPreview({
    required String program,
    String? academicYear,
    String? academicTerm,
  }) async => asMap(
    await client.get<dynamic>('promotion.preview', {
      'program': program,
      'academic_year': ?academicYear,
      'academic_term': ?academicTerm,
    }),
  );

  Future<Map<String, dynamic>> promote(Map<String, dynamic> payload) async =>
      asMap(
        await client.post<dynamic>('promotion.promote', {'payload': payload}),
      );

  Future<Map<String, dynamic>> markRepeated(
    String student,
    String group, {
    String? notes,
  }) async => asMap(
    await client.post<dynamic>('promotion.mark_repeated', {
      'student': student,
      'student_group': group,
      'notes': ?notes,
    }),
  );
}
