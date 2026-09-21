/// Backend location.
///
/// Override at build time without touching source:
///   flutter run --dart-define=API_BASE=https://school.example.com
///
/// The default points at the shared test site. Users can change it on the
/// device from the gear on the login screen, which is how a school points the
/// app at its own Frappe site.
const String kApiBase = String.fromEnvironment(
  'API_BASE',
  defaultValue: 'https://test3.matchprosys.com',
);

/// سياسة الخصوصية المنشورة. الرابط نفسه المسجَّل في المتجرين، ومن الإعدادات
/// يُفتح في المتصفّح: مراجع المتجر يبحث عنه داخل التطبيق لا في القائمة فقط.
const String kPrivacyPolicyUrl =
    'https://matchprosys.com/privacy-match-education.html';
