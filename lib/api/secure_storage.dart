import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The one secure store the whole app uses — the session token, the
/// remembered sign-in and the cached account all go through it.
///
/// Why one, and why these options. On Android, version 9 of the library keeps
/// both of its modes in the same file and builds its cipher once, from
/// whichever mode is used first; the token was read in the plain mode while
/// everything else used the encrypted one. Depending on the order of calls
/// that left values the other mode could not decrypt, every read threw, the
/// start-up never finished, and the app spun on its splash until the user
/// cleared its data (reported 2026-10). The background notification check
/// reads the same store from a second engine, which made it likelier still.
///
/// `encryptedSharedPreferences` moves anything saved in the old mode into the
/// encrypted one on first use, so signed-in users stay signed in.
/// `resetOnError` makes the library wipe a store it can no longer decrypt
/// instead of failing on it — the user signs in again, nothing hangs.
const secureStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(
    encryptedSharedPreferences: true,
    resetOnError: true,
  ),
);

/// Long enough for a slow keystore, short enough that a stuck one cannot hold
/// the app on its splash.
const _limit = Duration(seconds: 6);

/// A value, or `null` — never an exception, never a wait past [_limit].
Future<String?> secureRead(String key) async {
  try {
    return await secureStorage.read(key: key).timeout(_limit);
  } catch (e) {
    debugPrint('secureRead($key): $e');
    return null;
  }
}

/// Whether the value was stored. A failure is logged, not thrown: losing a
/// remembered value means signing in again, not a broken screen.
Future<bool> secureWrite(String key, String value) async {
  try {
    await secureStorage.write(key: key, value: value).timeout(_limit);
    return true;
  } catch (e) {
    debugPrint('secureWrite($key): $e');
    return false;
  }
}

Future<void> secureDelete(String key) async {
  try {
    await secureStorage.delete(key: key).timeout(_limit);
  } catch (e) {
    debugPrint('secureDelete($key): $e');
  }
}

/// Everything in the store — the way out when it cannot be trusted.
Future<void> secureWipe() async {
  try {
    await secureStorage.deleteAll().timeout(_limit);
  } catch (e) {
    debugPrint('secureWipe: $e');
  }
}
