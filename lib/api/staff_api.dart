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
}
