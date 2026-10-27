import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:match_education/api/api.dart';
import 'package:match_education/api/client.dart';
import 'package:match_education/api/logger.dart';
import 'package:match_education/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a corrupted Android secure store looks like from Dart: every read
/// throws (BadPaddingException behind a PlatformException).
class _BrokenStore implements TokenStore {
  @override
  Future<String?> read() async => throw Exception('BadPaddingException');
  @override
  Future<void> write(String value) async => throw Exception('BadPaddingException');
  @override
  Future<void> delete() async => throw Exception('BadPaddingException');
}

/// A keystore that never answers.
class _StuckStore implements TokenStore {
  @override
  Future<String?> read() => Completer<String?>().future;
  @override
  Future<void> write(String value) async {}
  @override
  Future<void> delete() async {}
}

AppState _state(TokenStore store, {http.Client? inner}) {
  final client = ApiClient(
    baseUrl: 'https://school.test',
    logger: ApiLogger(),
    store: store,
    inner: inner ?? MockClient((_) async => http.Response('{}', 500)),
  );
  return AppState(api: Api(client));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('a secure store that throws no longer holds the app on its splash', () async {
    final app = _state(_BrokenStore());
    await app.bootstrap();
    expect(app.ready, isTrue);
    expect(app.signedIn, isFalse); // the login screen, not an endless spinner
  });

  test('start over leaves a stuck start-up for the login screen', () async {
    final app = _state(_StuckStore());
    unawaited(app.bootstrap()); // never finishes on its own
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(app.ready, isFalse);
    await app.startOver(); // the splash's «تسجيل الدخول من جديد»
    expect(app.ready, isTrue);
    expect(app.signedIn, isFalse);
  });
}
