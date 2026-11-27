import '../models/json.dart';
import 'api.dart';

/// «تقرير الغياب» — who was away, whom to call, and the patterns. The web's
/// `app.absence-report.tsx` over `absence_report.py`. The server decides the
/// scope: the school for the office, a teacher's sections, a family's own
/// children — and whether guardians' numbers may be shown at all.
extension AbsenceApi on Api {
  Future<Map<String, dynamic>> absenceOptions() async =>
      asMap(await client.get<dynamic>('absence_report.options'));

  Future<Map<String, dynamic>> absenceReport({
    required String dateFrom,
    required String dateTo,
    String? program,
    String? section,
    String? student,
  }) async => asMap(
    await client.get<dynamic>('absence_report.report', {
      'date_from': dateFrom,
      'date_to': dateTo,
      'program': ?program,
      'student_group': ?section,
      'student': ?student,
    }),
  );

  Future<Map<String, dynamic>> absenceStudentFile({
    required String student,
    required String dateFrom,
    required String dateTo,
  }) async => asMap(
    await client.get<dynamic>('absence_report.student_file', {
      'student': student,
      'date_from': dateFrom,
      'date_to': dateTo,
    }),
  );
}
