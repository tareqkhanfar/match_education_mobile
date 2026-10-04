import 'dart:convert';

import '../models/json.dart';
import 'api.dart';

/// نداءات المكتب الأحدث: طلبات المتسع، والطلاب المنقولون، وجدول الإشغال،
/// وجدول المناوبة. الأسماء والحمولات منسوخة من `src/lib/api` في الويب.
extension OfficeApi on Api {
  Future<Map<String, dynamic>> _get(
    String method, [
    Map<String, dynamic> params = const {},
  ]) async => asMap(
    await client.get<dynamic>(method, {
      for (final e in params.entries)
        if (e.value != null) e.key: e.value,
    }),
  );

  Future<Map<String, dynamic>> _post(
    String method, [
    Map<String, dynamic> body = const {},
  ]) async => asMap(
    await client.post<dynamic>(method, {
      for (final e in body.entries)
        if (e.value != null) e.key: e.value,
    }),
  );

  // ------------------------------------------------------- طلبات المتسع

  Future<Map<String, dynamic>> admissionRequestOptions() =>
      _get('admission_requests.options');

  Future<Map<String, dynamic>> admissionRequests({
    String? status,
    String? search,
  }) => _get('admission_requests.list_requests', {
    'status': status,
    'search': search,
  });

  Future<Map<String, dynamic>> admissionRequest(String id) =>
      _get('admission_requests.get_request', {'request': id});

  Future<Map<String, dynamic>> saveAdmissionRequest(
    Map<String, dynamic> payload,
  ) => _post('admission_requests.save_request', {'payload': payload});

  /// confirm_request · reopen_request · cancel_request · delete_request ·
  /// to_application — كلها تأخذ رقم الطلب وحده.
  Future<Map<String, dynamic>> admissionRequestAction(
    String action,
    String id,
  ) => _post('admission_requests.$action', {'request': id});

  Future<Map<String, dynamic>> admissionLetter(String id) =>
      _get('admission_requests.preview', {'request': id});

  // ------------------------------------------------------ الطلاب المنقولون

  Future<Map<String, dynamic>> transferOptions() => _get('transfers.options');

  Future<Map<String, dynamic>> transfers({String? status, String? search}) =>
      _get('transfers.list_transfers', {'status': status, 'search': search});

  Future<Map<String, dynamic>> transfer(String id) =>
      _get('transfers.get_transfer', {'transfer': id});

  Future<Map<String, dynamic>> transferPrefill(String student) =>
      _get('transfers.prefill', {'student': student});

  Future<Map<String, dynamic>> saveTransfer(Map<String, dynamic> payload) =>
      _post('transfers.save_transfer', {'payload': payload});

  /// complete_transfer · cancel_transfer · delete_transfer.
  Future<Map<String, dynamic>> transferAction(String action, String id) =>
      _post('transfers.$action', {'transfer': id});

  Future<Map<String, dynamic>> transferCertificate(String id) =>
      _get('transfers.preview', {'transfer': id});

  // ----------------------------------------------------------- جدول الإشغال

  Future<Map<String, dynamic>> coverOptions() => _get('cover_schedule.options');

  /// الجدول بالقاعدة المحفوظة (القاعدة تُعدَّل من الويب).
  Future<Map<String, dynamic>> generateCover() =>
      _get('cover_schedule.generate');

  Future<Map<String, dynamic>> savedCover(String id) =>
      _get('cover_schedule.get_table', {'saved': id});

  Future<Map<String, dynamic>> saveCoverTable() =>
      _post('cover_schedule.save_table');

  Future<Map<String, dynamic>> deleteCoverTable(String id) =>
      _post('cover_schedule.delete_table', {'saved': id});

  Future<Map<String, dynamic>> coverPrint([String? saved]) =>
      _get('cover_schedule.print_table', {'saved': saved});

  // ---------------------------------------------------------- جدول المناوبة

  Future<Map<String, dynamic>> dutyPrograms() =>
      _get('duty_schedule.list_programs');

  Future<Map<String, dynamic>> saveDutyProgram(Map<String, dynamic> payload) =>
      _post('duty_schedule.save_program', {'payload': payload});

  Future<Map<String, dynamic>> deleteDutyProgram(String id) =>
      _post('duty_schedule.delete_program', {'program': id});

  Future<Map<String, dynamic>> dutyPrint({
    List<String> programs = const [],
    bool onePerPage = false,
  }) => _get('duty_schedule.print_programs', {
    if (programs.isNotEmpty) 'programs': jsonEncode(programs),
    if (onePerPage) 'one_per_page': 1,
  });
}
