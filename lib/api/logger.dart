import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

/// One logged HTTP round trip.
class ApiLogEntry {
  ApiLogEntry({
    required this.method,
    required this.httpMethod,
    required this.url,
    required this.startedAt,
    this.requestBody,
    this.requestHeaders,
  });

  /// The `match_schools.api` method, e.g. `auth.login`.
  final String method;

  /// GET / POST / UPLOAD.
  final String httpMethod;
  final String url;
  final DateTime startedAt;
  final Object? requestBody;
  final Map<String, String>? requestHeaders;

  int? status;
  Object? responseBody;
  String? error;
  Duration? duration;

  bool get pending => status == null && error == null;
  bool get ok =>
      status != null && status! >= 200 && status! < 300 && error == null;

  /// Pretty JSON for the detail view, falling back to `toString` for anything
  /// that will not encode.
  static String pretty(Object? value) {
    if (value == null) return '—';
    if (value is String) {
      // A raw body string is usually JSON already; re-encode it so it indents.
      try {
        return const JsonEncoder.withIndent('  ').convert(jsonDecode(value));
      } catch (_) {
        return value;
      }
    }
    try {
      return const JsonEncoder.withIndent('  ').convert(value);
    } catch (_) {
      return value.toString();
    }
  }

  String get requestJson => pretty(requestBody);
  String get responseJson => pretty(responseBody);

  String get timeLabel {
    final h = startedAt.hour.toString().padLeft(2, '0');
    final m = startedAt.minute.toString().padLeft(2, '0');
    final s = startedAt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

/// In-app API log. Every call the app makes is recorded here so the network
/// traffic can be inspected on the device, without a proxy or a desktop
/// debugger attached.
class ApiLogger extends ChangeNotifier {
  ApiLogger({this.capacity = 200});

  /// Keep the log bounded — this lives for the whole session.
  final int capacity;

  final _entries = Queue<ApiLogEntry>();

  /// Newest first, which is the order the log screen shows.
  List<ApiLogEntry> get entries => _entries.toList();

  int get length => _entries.length;

  ApiLogEntry start({
    required String method,
    required String httpMethod,
    required String url,
    Object? requestBody,
    Map<String, String>? requestHeaders,
  }) {
    final entry = ApiLogEntry(
      method: method,
      httpMethod: httpMethod,
      url: url,
      startedAt: DateTime.now(),
      requestBody: requestBody,
      // Never keep the session cookie in a log the user can read and share.
      requestHeaders: requestHeaders == null
          ? null
          : {
              for (final e in requestHeaders.entries)
                e.key: e.key.toLowerCase() == 'cookie' ? '«session»' : e.value,
            },
    );
    _entries.addFirst(entry);
    while (_entries.length > capacity) {
      _entries.removeLast();
    }
    _log(entry, '→');
    notifyListeners();
    return entry;
  }

  void finish(
    ApiLogEntry entry, {
    int? status,
    Object? responseBody,
    String? error,
  }) {
    entry.status = status;
    entry.responseBody = responseBody;
    entry.error = error;
    entry.duration = DateTime.now().difference(entry.startedAt);
    _log(entry, '←');
    notifyListeners();
  }

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  /// Mirror to the debug console as well, so `flutter run` shows the traffic
  /// without opening the in-app log.
  void _log(ApiLogEntry entry, String arrow) {
    if (!kDebugMode) return;
    if (arrow == '→') {
      debugPrint('→ ${entry.httpMethod} ${entry.url}');
      if (entry.requestBody != null) {
        debugPrint('  request: ${ApiLogEntry.pretty(entry.requestBody)}');
      }
    } else {
      final ms = entry.duration?.inMilliseconds;
      debugPrint(
        '← ${entry.status ?? 'ERR'} ${entry.method}'
        '${ms != null ? ' (${ms}ms)' : ''}'
        '${entry.error != null ? ' — ${entry.error}' : ''}',
      );
      if (entry.responseBody != null) {
        debugPrint('  response: ${ApiLogEntry.pretty(entry.responseBody)}');
      }
    }
  }
}
