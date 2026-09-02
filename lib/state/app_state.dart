import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import 'app_lock.dart';
import 'push.dart';

/// Session, theme and the active-child choice — the mobile counterpart of the
/// web app's `AppProvider` (`src/lib/app-context.tsx`).
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState({required this.api}) {
    WidgetsBinding.instance.addObserver(this);
  }

  final Api api;

  static const _themeKey = 'match-edu-theme';
  static const _langKey = 'match-edu-language';
  static const _activeChildKey = 'match-edu-active-child';

  Session? _session;
  bool _ready = false;
  bool _signingIn = false;
  String? _signInError;
  ThemeMode _themeMode = ThemeMode.light;
  AppLanguage _language = AppLanguage.ar;
  String? _activeChild;

  Session? get session => _session;
  bool get signedIn => _session != null;
  bool get ready => _ready;
  bool get signingIn => _signingIn;
  String? get signInError => _signInError;
  ThemeMode get themeMode => _themeMode;

  /// لغة الواجهة. الاتجاه يتبعها: العربية RTL والإنجليزية LTR.
  AppLanguage get language => _language;
  Locale get locale => Locale(_language == AppLanguage.en ? 'en' : 'ar');

  /// Falls back to student so the shell always has a persona to render; the
  /// real one always comes from the backend session, never from the client.
  Role get role => _session?.role ?? Role.student;

  List<ChildRef> get children => _session?.scope.children ?? const [];

  /// The child a guardian is currently looking at. Without a single choice
  /// here each screen would pick whichever child it happened to load first.
  String? get activeChild => _activeChild;

  ChildRef? get activeChildRef {
    final id = _activeChild;
    if (id == null) return null;
    for (final child in children) {
      if (child.id == id) return child;
    }
    return null;
  }

  /// The student whose records the current screens should show: a guardian's
  /// selected child, or the signed-in student themselves.
  String? get viewedStudent => switch (role) {
    Role.parent => _activeChild,
    Role.student => _session?.scope.student,
    _ => null,
  };

  /// آخر مرة تحقّقنا فيها من الجلسة — لتفادي نداء `me` عند كل استئناف.
  DateTime _lastCheck = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// دورة حياة أندرويد.
  ///
  /// حين يعود المستخدم للتطبيق بعد فترة قد تكون جلسته انتهت على الخادم.
  /// نتحقّق بهدوء ونُخرجه إن لزم، بدل أن يصطدم بخطأ في كل شاشة.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!signedIn) return;
    // فحص واحد كل خمس دقائق يكفي؛ الاستئناف المتكرّر لا يُغرق الشبكة.
    if (DateTime.now().difference(_lastCheck) < const Duration(minutes: 5)) {
      return;
    }
    _revalidate();
  }

  Future<void> _revalidate() async {
    _lastCheck = DateTime.now();
    try {
      _session = await api.me();
      notifyListeners();
    } on ApiError catch (e) {
      // الجلسة منتهية فعلاً ⇒ نُخرج المستخدم. أي خطأ آخر (شبكة مثلاً)
      // يُترك كما هو حتى لا نُخرجه لمجرد انقطاع مؤقّت.
      if (e.isUnauthorised) await handleExpiredSession();
    } catch (_) {
      // انقطاع شبكة عابر: لا شيء نفعله هنا.
    }
  }

  Future<void> bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final storedTheme = prefs.getString(_themeKey);
    if (storedTheme == 'dark') _themeMode = ThemeMode.dark;
    if (prefs.getString(_langKey) == 'en') _language = AppLanguage.en;

    await api.client.restore();
    if (api.client.hasSession) {
      try {
        _session = await api.me();
        await _restoreActiveChild(prefs);
        unawaited(Push.init(api));
      } on ApiError {
        // A stale cookie: drop it and show the login screen.
        await api.client.clearSession();
        _session = null;
      }
    }
    _lastCheck = DateTime.now();
    _ready = true;
    notifyListeners();
  }

  Future<void> _restoreActiveChild(SharedPreferences prefs) async {
    final kids = children;
    if (kids.isEmpty) {
      _activeChild = null;
      return;
    }
    // Only restore a stored id that still belongs to this guardian — a stale
    // one would silently scope every screen to nothing.
    final stored = prefs.getString(_activeChildKey);
    final valid = stored != null && kids.any((k) => k.id == stored);
    _activeChild = valid ? stored : kids.first.id;
  }

  Future<bool> signIn(String email, String password) async {
    _signingIn = true;
    _signInError = null;
    notifyListeners();
    try {
      _session = await api.login(email, password);
      final prefs = await SharedPreferences.getInstance();
      await _restoreActiveChild(prefs);
      // وليّ أمر لأكثر من ابن يُسأل عمّن يريد بدل أن يُفتح له الأول صامتاً:
      // من يقرأ علامات ابن وهو يظنّها لآخر لا شيء في الشاشة يصحّح له ظنّه.
      // الابن الواحد لا سؤال فيه، فيُفتح مباشرة.
      if (role == Role.parent && children.length > 1) _activeChild = null;
      // تسجيل الجهاز بعد الدخول لا قبله: التسجيل يربط الرمز بالحساب،
      // ويحتاج جلسة قائمة.
      unawaited(Push.init(api));
      return true;
    } on ApiError catch (error) {
      _signInError = error.displayIn(_language == AppLanguage.ar);
      return false;
    } catch (_) {
      _signInError = Strings(_language).cannotReachServer;
      return false;
    } finally {
      _signingIn = false;
      notifyListeners();
    }
  }

  /// تُستدعى حين يرفض الخادم الجلسة أثناء الاستخدام.
  ///
  /// نُخرج المستخدم بهدوء إلى شاشة الدخول بدل ترك الشاشات تعرض أخطاء
  /// متكرّرة لا يستطيع فعل شيء حيالها.
  Future<void> handleExpiredSession() async {
    if (_session == null) return;
    await api.client.clearSession();
    _session = null;
    _activeChild = null;
    _signInError = Strings(_language).errAuth;
    notifyListeners();
  }

  Future<void> signOut() async {
    // قبل إسقاط الجلسة: بعدها لن يقبل الخادم طلب إلغاء التسجيل، ويبقى
    // الجهاز مرتبطاً بالحساب السابق فتصل إشعاراته إلى من يدخل بعده.
    await Push.unregister(api);
    await api.logout();
    _session = null;
    _activeChild = null;
    AppLock.instance.reset();
    notifyListeners();
  }

  /// بعد تغيير كلمة المرور المؤقّتة يسقط شرط التغيير الإجباري.
  void clearMustChangePassword() {
    final s = _session;
    if (s == null || !s.mustChangePassword) return;
    _session = s.withoutPasswordChange();
    notifyListeners();
  }

  /// العودة إلى شاشة اختيار الابن من داخل التطبيق.
  Future<void> clearActiveChild() async {
    _activeChild = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeChildKey);
    notifyListeners();
  }

  Future<void> setActiveChild(String? student) async {
    _activeChild = student;
    final prefs = await SharedPreferences.getInstance();
    if (student != null) {
      await prefs.setString(_activeChildKey, student);
    } else {
      await prefs.remove(_activeChildKey);
    }
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage value) async {
    if (value == _language) return;
    _language = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, value == AppLanguage.en ? 'en' : 'ar');
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _themeMode = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _themeKey,
      _themeMode == ThemeMode.dark ? 'dark' : 'light',
    );
    notifyListeners();
  }
}
