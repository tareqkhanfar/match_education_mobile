import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'logger.dart';
import 'secure_storage.dart';

/// Where the session cookie is kept between runs.
///
/// An interface rather than a direct dependency on secure storage: that plugin
/// needs a platform channel, which would make the client untestable off-device.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

/// The real store — the OS keychain / Android keystore, through the app's one
/// secure store (`secure_storage.dart`). Never throws and never waits long: a
/// token that cannot be read means signing in again, not an app stuck on its
/// splash.
class SecureTokenStore implements TokenStore {
  const SecureTokenStore();

  static const _key = 'match_edu_sid';

  @override
  Future<String?> read() => secureRead(_key);

  @override
  Future<void> write(String value) async {
    await secureWrite(_key, value);
  }

  @override
  Future<void> delete() => secureDelete(_key);
}

/// In-memory store, for tests and for any run without a keychain.
class MemoryTokenStore implements TokenStore {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;

  @override
  Future<void> delete() async => _value = null;
}

/// سبب الفشل، لتقرّر الشاشة كيف تتصرّف: تعيد المحاولة، أم تطلب الدخول،
/// أم تعرض رسالة فقط.
enum ApiFailure {
  /// لا اتصال بالشبكة أو الخادم غير متاح.
  network,

  /// الخادم لم يردّ في الوقت المتاح.
  timeout,

  /// الجلسة منتهية أو غير مصرّح.
  auth,

  /// الخادم رفض الطلب لسبب يخصّ المستخدم (رسالة قابلة للعرض).
  rejected,

  /// خطأ داخلي في الخادم.
  server,
}

class ApiError implements Exception {
  ApiError(
    this.message,
    this.status, {
    this.messageAr = '',
    this.data,
    ApiFailure? kind,
  }) : kind = kind ?? _kindFor(status);

  final String message;
  final int status;
  final String messageAr;
  final Object? data;
  final ApiFailure kind;

  static ApiFailure _kindFor(int status) {
    if (status == 401 || status == 403) return ApiFailure.auth;
    if (status >= 500) return ApiFailure.server;
    return ApiFailure.rejected;
  }

  /// فشل شبكة أو مهلة: يستحقّ زر "إعادة المحاولة".
  factory ApiError.network([String? detail]) => ApiError(
    detail ?? 'Network unreachable',
    0,
    messageAr: 'تعذّر الاتصال بالخادم. تحقّق من اتصالك بالإنترنت.',
    kind: ApiFailure.network,
  );

  factory ApiError.timeout() => ApiError(
    'Request timed out',
    0,
    messageAr: 'استغرق الخادم وقتاً طويلاً. حاول مرة أخرى.',
    kind: ApiFailure.timeout,
  );

  /// نص جاهز للعرض بلغة الشاشة.
  ///
  /// رسالة الخادم تصل بلغتين، ونحن نفضّلها لأنها الأدقّ بالسياق. حين تغيب
  /// نستبدل النصّ التقني برسالة مفهومة، مترجَمة عبر [displayIn].
  String displayIn(bool arabic) {
    if (arabic && messageAr.isNotEmpty) return messageAr;
    if (!arabic && message.isNotEmpty && status > 0) return message;
    if (messageAr.isNotEmpty) return messageAr;
    return switch (kind) {
      ApiFailure.network =>
        arabic
            ? 'تعذّر الاتصال بالخادم. تحقّق من اتصالك بالإنترنت.'
            : 'Cannot reach the server. Check your internet connection.',
      ApiFailure.timeout =>
        arabic
            ? 'استغرق الخادم وقتاً طويلاً. حاول مرة أخرى.'
            : 'The server took too long. Please try again.',
      ApiFailure.auth =>
        arabic
            ? 'انتهت الجلسة. يُرجى تسجيل الدخول من جديد.'
            : 'Your session expired. Please sign in again.',
      ApiFailure.server =>
        arabic
            ? 'حدث خطأ في الخادم. تم تسجيله للمراجعة.'
            : 'A server error occurred. It has been logged for review.',
      ApiFailure.rejected =>
        arabic ? 'تعذّر إتمام الطلب.' : 'The request could not be completed.',
    };
  }

  /// النص العربي — يُستخدم حين لا تتوفّر لغة الشاشة (سجلّات، اختبارات).
  String get display {
    if (messageAr.isNotEmpty) return messageAr;
    return switch (kind) {
      ApiFailure.network => 'تعذّر الاتصال بالخادم. تحقّق من اتصالك بالإنترنت.',
      ApiFailure.timeout => 'استغرق الخادم وقتاً طويلاً. حاول مرة أخرى.',
      ApiFailure.auth => 'انتهت الجلسة. يُرجى تسجيل الدخول من جديد.',
      ApiFailure.server => 'حدث خطأ في الخادم. تم تسجيله للمراجعة.',
      ApiFailure.rejected =>
        message.isNotEmpty ? message : 'تعذّر إتمام الطلب.',
    };
  }

  bool get isUnauthorised => kind == ApiFailure.auth;

  /// هل يُجدي أن يعيد المستخدم المحاولة؟
  bool get canRetry =>
      kind == ApiFailure.network ||
      kind == ApiFailure.timeout ||
      kind == ApiFailure.server;

  @override
  String toString() => 'ApiError($status, $kind): $message';
}

/// يحوّل أي استثناء إلى `ApiError` برسالة عربية مفهومة.
///
/// بدون هذا تصل نصوص مثل "SocketException: Failed host lookup" إلى
/// الشاشة كما هي.
ApiError asApiError(Object error) {
  if (error is ApiError) return error;
  if (error is TimeoutException) return ApiError.timeout();
  if (error is SocketException) return ApiError.network(error.message);
  if (error is HandshakeException) {
    return ApiError(
      error.toString(),
      0,
      messageAr: 'تعذّر تأمين الاتصال بالخادم.',
      kind: ApiFailure.network,
    );
  }
  if (error is HttpException || error is FormatException) {
    return ApiError(
      error.toString(),
      0,
      messageAr: 'ردّ الخادم غير مفهوم. حاول مرة أخرى.',
      kind: ApiFailure.server,
    );
  }
  return ApiError.network(error.toString());
}

/// Thin client for the Match Schools backend (Frappe), mirroring the web
/// app's `src/lib/api/client.ts`.
///
/// Every endpoint answers with the same flat envelope:
///   { success, data, message_en, message_ar }
/// which Frappe itself wraps once more in `message`.
///
/// Auth is cookie-based. A browser keeps the `sid` cookie for us; on mobile
/// there is no cookie jar, so we persist `sid` in secure storage and attach it
/// to every request by hand.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.logger,
    http.Client? inner,
    TokenStore? store,
  }) : _baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
       _http = inner ?? http.Client(),
       _store = store ?? const SecureTokenStore();

  /// Base URL of the Frappe site. Mutable: the user sets it from the login
  /// screen's settings sheet, and every later call follows it.
  String _baseUrl;
  String get baseUrl => _baseUrl;
  set baseUrl(String value) => _baseUrl = value.replaceAll(RegExp(r'/+$'), '');

  final ApiLogger logger;
  final http.Client _http;
  final TokenStore _store;

  /// يُستدعى حين يرفض الخادم الجلسة أثناء الاستخدام.
  ///
  /// بدونه تبقى كل شاشة تعرض «انتهت الجلسة» بلا مخرج، فيظنّ المستخدم
  /// أن التطبيق معطّل بينما يكفيه تسجيل دخول جديد.
  void Function()? onSessionExpired;

  static const _methodPrefix = 'match_schools.api';

  /// مهلة كل طلب. بدونها قد تتجمّد الشاشة على مؤشّر تحميل بلا نهاية
  /// حين تنقطع الشبكة فجأة.
  static const _timeout = Duration(seconds: 30);

  String? _sid;

  /// Restore the session cookie saved by a previous run, so a returning user
  /// lands on their dashboard instead of the login screen.
  Future<void> restore() async {
    _sid = await _store.read();
  }

  bool get hasSession => _sid != null && _sid!.isNotEmpty;

  Future<void> _saveSid(String sid) async {
    _sid = sid;
    await _store.write(sid);
  }

  Future<void> clearSession() async {
    _sid = null;
    await _store.delete();
  }

  Uri _endpoint(String method, [Map<String, dynamic>? query]) {
    final base = _baseUrl.replaceAll(RegExp(r'/+$'), '');
    final params = <String, String>{};
    query?.forEach((key, value) {
      if (value == null || value == '') return;
      params[key] = value is Map || value is List
          ? jsonEncode(value)
          : '$value';
    });
    return Uri.parse(
      '$base/api/method/$_methodPrefix.$method',
    ).replace(queryParameters: params.isEmpty ? null : params);
  }

  Map<String, String> _headers({bool json = false}) => {
    'Accept': 'application/json',
    if (json) 'Content-Type': 'application/json',
    if (hasSession) 'Cookie': 'sid=$_sid',
  };

  /// Frappe sets `sid` via Set-Cookie on login. There is no cookie jar on
  /// mobile, so pull it off the response ourselves.
  void _captureSid(http.Response res) {
    final raw = res.headers['set-cookie'];
    if (raw == null) return;
    final match = RegExp(r'sid=([^;]+)').firstMatch(raw);
    final sid = match?.group(1);
    if (sid != null && sid.isNotEmpty && sid != 'Guest') _saveSid(sid);
  }

  T _parse<T>(http.Response res, String method, ApiLogEntry entry) {
    _captureSid(res);

    final text = utf8.decode(res.bodyBytes);
    Map<String, dynamic>? payload;
    if (text.isNotEmpty) {
      try {
        payload = jsonDecode(text) as Map<String, dynamic>;
      } catch (_) {
        logger.finish(
          entry,
          status: res.statusCode,
          responseBody: text,
          error: 'Malformed response',
        );
        throw ApiError('Malformed response from $method', res.statusCode);
      }
    }

    // Log the decoded body so the log screen can pretty-print it.
    logger.finish(entry, status: res.statusCode, responseBody: payload ?? text);

    // Frappe wraps whitelisted return values in `message`.
    final envelope = payload?['message'] as Map<String, dynamic>?;

    if (res.statusCode == 401 || res.statusCode == 403) {
      // لا نُبلّغ إن لم تكن هناك جلسة أصلاً (شاشة الدخول مثلاً).
      if (hasSession) onSessionExpired?.call();
    }

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final message =
          envelope?['message_en'] as String? ??
          payload?['exception'] as String? ??
          'Request to $method failed (${res.statusCode})';
      throw ApiError(
        message,
        res.statusCode,
        messageAr: envelope?['message_ar'] as String? ?? '',
      );
    }

    if (envelope == null) {
      throw ApiError('Empty response from $method', res.statusCode);
    }

    if (envelope['success'] != true) {
      throw ApiError(
        envelope['message_en'] as String? ?? 'Request to $method failed',
        res.statusCode,
        messageAr: envelope['message_ar'] as String? ?? '',
        data: envelope['data'],
      );
    }

    return envelope['data'] as T;
  }

  Future<T> get<T>(
    String method, [
    Map<String, dynamic> params = const {},
  ]) async {
    final uri = _endpoint(method, params);
    final headers = _headers();
    final entry = logger.start(
      method: method,
      httpMethod: 'GET',
      url: uri.toString(),
      requestBody: params.isEmpty ? null : params,
      requestHeaders: headers,
    );
    try {
      final res = await _http.get(uri, headers: headers).timeout(_timeout);
      return _parse<T>(res, method, entry);
    } on ApiError {
      rethrow;
    } catch (error) {
      // أخطاء النقل لا تمرّ بـ _parse، فنغلق السجل ونحوّلها لرسالة مفهومة.
      logger.finish(entry, error: error.toString());
      throw asApiError(error);
    }
  }

  Future<T> post<T>(
    String method, [
    Map<String, dynamic> body = const {},
  ]) async {
    final uri = _endpoint(method);
    final headers = _headers(json: true);
    final entry = logger.start(
      method: method,
      httpMethod: 'POST',
      url: uri.toString(),
      // Redact the password so credentials never land in a shareable log.
      requestBody: _redact(body),
      requestHeaders: headers,
    );
    try {
      final res = await _http
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(_timeout);
      return _parse<T>(res, method, entry);
    } on ApiError {
      rethrow;
    } catch (error) {
      logger.finish(entry, error: error.toString());
      throw asApiError(error);
    }
  }

  /// Multipart upload — used for assignment submissions. The boundary is set
  /// by the request itself, so no Content-Type header of our own.
  Future<T> upload<T>(
    String method,
    String filePath, {
    Map<String, String> fields = const {},
  }) async {
    final uri = _endpoint(method);
    final headers = _headers();
    final entry = logger.start(
      method: method,
      httpMethod: 'UPLOAD',
      url: uri.toString(),
      requestBody: {'file': filePath, ...fields},
      requestHeaders: headers,
    );
    try {
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll(headers)
        ..fields.addAll(fields)
        ..files.add(await http.MultipartFile.fromPath('file', filePath));
      // الرفع أبطأ من قراءة عادية، فيأخذ مهلة أوسع.
      final res = await http.Response.fromStream(
        await request.send(),
      ).timeout(const Duration(seconds: 90));
      return _parse<T>(res, method, entry);
    } on ApiError {
      rethrow;
    } catch (error) {
      logger.finish(entry, error: error.toString());
      throw asApiError(error);
    }
  }

  static Map<String, dynamic> _redact(Map<String, dynamic> body) {
    if (!body.containsKey('password')) return body;
    return {...body, 'password': '«redacted»'};
  }

  /// يطلب ملفاً يولّده الخادم (PDF، إكسل…) ويعيد بايتاته واسمه.
  ///
  /// الردّ JSON يعني رفضاً بغلافه المعتاد، فيُرمى [ApiError] برسالة الخادم.
  Future<({List<int> bytes, String? filename, String contentType})> download(
    String method, [
    Map<String, dynamic> body = const {},
  ]) async {
    final uri = _endpoint(method);
    final http.Response res;
    try {
      res = await _http
          .post(uri, headers: _headers(json: true), body: jsonEncode(body))
          .timeout(const Duration(seconds: 90));
    } on TimeoutException {
      throw ApiError.timeout();
    } on SocketException catch (e) {
      throw ApiError.network(e.message);
    } on http.ClientException catch (e) {
      throw ApiError.network(e.message);
    }
    final type = res.headers['content-type'] ?? '';
    if (res.statusCode != 200 || type.contains('application/json')) {
      Map<String, dynamic>? envelope;
      try {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        final message = decoded is Map ? decoded['message'] : null;
        if (message is Map<String, dynamic>) envelope = message;
      } catch (_) {}
      throw ApiError(
        envelope?['message_en'] as String? ??
            'Download of $method failed (${res.statusCode})',
        res.statusCode == 200 ? 417 : res.statusCode,
        messageAr: envelope?['message_ar'] as String? ?? '',
        data: envelope?['data'],
      );
    }
    final disposition = res.headers['content-disposition'] ?? '';
    String? name;
    final encoded = RegExp(
      r"filename\*=UTF-8''([^;]+)",
      caseSensitive: false,
    ).firstMatch(disposition);
    if (encoded != null) {
      try {
        name = Uri.decodeComponent(encoded.group(1)!);
      } catch (_) {}
    }
    name ??= RegExp(
      r'filename="?([^";]+)"?',
      caseSensitive: false,
    ).firstMatch(disposition)?.group(1);
    return (bytes: res.bodyBytes.toList(), filename: name, contentType: type);
  }

  /// Headers that let `Image.network` reach `/private/files`, which Frappe
  /// serves only to an authenticated session.
  Map<String, String> get fileHeaders =>
      hasSession ? {'Cookie': 'sid=$_sid'} : const {};

  /// Absolute URL for a stored file, so images resolve on a device that is not
  /// serving the site itself.
  String fileUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    if (RegExp(r'^https?://', caseSensitive: false).hasMatch(url)) return url;
    final base = _baseUrl.replaceAll(RegExp(r'/+$'), '');
    return '$base${url.startsWith('/') ? '' : '/'}$url';
  }

  void close() => _http.close();
}
