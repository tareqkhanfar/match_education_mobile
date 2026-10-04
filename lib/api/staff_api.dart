import '../models/json.dart';
import 'api.dart';

/// نداءات يشترك فيها الطاقم كله (المعلّم والإدارة والسكرتاريا): ملف الطالب
/// ومرفقات السجلات. ما يخصّ المعلّم وحده في `teacher_api.dart`.
extension StaffApi on Api {
  /// ملف الطالب الكامل في نداء واحد: الهوية والتسجيل والأسرة والحضور
  /// والدرجات والواجبات والاختبارات والسلوك والصحة والخدمات والجدول، والمالية
  /// للإدارة فقط (`billing` تصل `null` لغيرها).
  Future<Map<String, dynamic>> studentDossier(String student) async => asMap(
    await client.get<dynamic>('dossier.student_dossier', {'student': student}),
  );

  /// مستندات سجلّ: `{canWrite, attachments, maxBytes, allowed}`.
  Future<Map<String, dynamic>> attachmentsOf(
    String doctype,
    String name,
  ) async => asMap(
    await client.get<dynamic>('attachments.list_attachments', {
      'doctype': doctype,
      'name': name,
    }),
  );

  Future<Map<String, dynamic>> uploadRecordAttachment(
    String doctype,
    String name,
    String path,
  ) async => asMap(
    await client.upload<dynamic>(
      'attachments.upload_attachment',
      path,
      fields: {'doctype': doctype, 'name': name},
    ),
  );

  Future<void> deleteRecordAttachment(String attachment) =>
      client.post<dynamic>('attachments.delete_attachment', {
        'attachment': attachment,
      });

  // ------------------------------------------------------------ نماذج التقييم

  /// `{forms: [{id, title, form_type, scale_type, is_active, criteria_count,
  /// entry_count, can_edit}], form_types, scale_types, presets}`.
  Future<Map<String, dynamic>> evaluationForms({
    String? formType,
    String? studentGroup,
  }) async => asMap(
    await client.get<dynamic>('evaluations.list_forms', {
      'form_type': ?formType,
      'student_group': ?studentGroup,
    }),
  );

  /// النموذج ببنوده (`criteria: [{key, category, item, max_score}]`) ومقياسه.
  Future<Map<String, dynamic>> evaluationForm(String form) async =>
      asMap(await client.get<dynamic>('evaluations.get_form', {'form': form}));

  Future<Map<String, dynamic>> saveEvaluationForm(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('evaluations.save_form', {'payload': payload}),
  );

  /// يُحذف إن لم يُستخدم، ويُعطَّل إن استُخدم (`deactivated: true`).
  Future<Map<String, dynamic>> deleteEvaluationForm(String form) async => asMap(
    await client.post<dynamic>('evaluations.delete_form', {'form': form}),
  );

  /// شعبة كاملة على نموذج: `{form, students: [{id, name, entry, total, is_published}],
  /// answers: {student: {criterionKey: {value, score, note}}}}`.
  Future<Map<String, dynamic>> evaluationGrid(
    String form,
    String studentGroup,
  ) async => asMap(
    await client.get<dynamic>('evaluations.grid', {
      'form': form,
      'student_group': studentGroup,
    }),
  );

  /// `rows: {student: {values: {key: {value}}}}` — كل إجابات الطالب لا
  /// المتغيّر منها فقط: الخادم يستبدل مجموعة الإجابات كاملة.
  Future<Map<String, dynamic>> saveEvaluationGrid(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('evaluations.save_grid', {'payload': payload}),
  );

  Future<Map<String, dynamic>> publishEvaluations(
    List<String> entries,
    bool published,
  ) async => asMap(
    await client.post<dynamic>('evaluations.publish_entries', {
      'payload': {'entries': entries, 'is_published': published ? 1 : 0},
    }),
  );

  /// تقييم طالب واحد: `{form, student, student_group, values, notes, is_published}`.
  Future<Map<String, dynamic>> saveEvaluationEntry(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('evaluations.save_entry', {'payload': payload}),
  );

  /// تقييمات طالب عبر النماذج كلها (للطاقم: المنشور وغيره).
  Future<Map<String, dynamic>> studentEvaluationsRaw(String student) async =>
      asMap(
        await client.get<dynamic>('evaluations.student_evaluations', {
          'student': student,
        }),
      );

  /// كل ما سُجّل للطالب من نماذج وتقييمات وطلبات، مع النداء الذي يطبع كلّاً.
  Future<Map<String, dynamic>> studentDocuments(String student) async => asMap(
    await client.get<dynamic>('student_forms.student_documents', {
      'student': student,
    }),
  );

  /// يطبع مستنداً بالنداء الذي سمّاه الخادم له (`print.method` و
  /// `print.params` في قائمة «النماذج»).
  Future<Map<String, dynamic>> callPrint(
    String method,
    Map<String, dynamic> params,
  ) async => asMap(
    await client.get<dynamic>(method, {
      for (final e in params.entries) e.key: '${e.value}',
    }),
  );
}
