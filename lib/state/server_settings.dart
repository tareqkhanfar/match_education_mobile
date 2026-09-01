import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Where the app points. Schools are separate Frappe sites, so the server URL
/// has to be something the user can set on the device rather than a value
/// baked in at build time.
class ServerSettings extends ChangeNotifier {
  ServerSettings({required this.onChanged});

  /// Called whenever the base URL changes, so the API client can follow it.
  final ValueChanged<String> onChanged;

  static const _key = 'match-edu-server-url';

  String _baseUrl = kApiBase;
  String get baseUrl => _baseUrl;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_key);
    if (stored != null && stored.isNotEmpty) {
      _baseUrl = stored;
      onChanged(_baseUrl);
      notifyListeners();
    }
  }

  Future<void> save(String url) async {
    final cleaned = normalise(url);
    _baseUrl = cleaned;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, cleaned);
    onChanged(cleaned);
    notifyListeners();
  }

  /// Accept what people actually type — "school.example.com", a trailing
  /// slash, stray spaces — and turn it into a usable origin.
  static String normalise(String input) {
    var value = input.trim();
    if (value.isEmpty) return value;
    if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(value)) {
      // Plain host: assume TLS unless it is clearly a local address, which is
      // almost never served over HTTPS in development.
      final isLocal = RegExp(
        r'^(localhost|127\.0\.0\.1|10\.0\.2\.2|192\.168\.|10\.|172\.(1[6-9]|2\d|3[01])\.)',
      ).hasMatch(value);
      value = '${isLocal ? 'http' : 'https'}://$value';
    }
    return value.replaceAll(RegExp(r'/+$'), '');
  }

  /// Whether a string looks like something we can call.
  static String? validate(String input, {bool arabic = true}) {
    final value = input.trim();
    if (value.isEmpty) {
      return arabic ? 'أدخل عنوان الخادم' : 'Enter the server address';
    }
    final uri = Uri.tryParse(normalise(value));
    if (uri == null || uri.host.isEmpty) {
      return arabic ? 'عنوان غير صالح' : 'Invalid address';
    }
    return null;
  }
}
