import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../api/teacher_api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../models/period.dart';
import 'app_lock.dart';
import 'push.dart';
import 'saved_credentials.dart';
import '../api/secure_storage.dart';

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

  /// خرج المستخدم بنفسه من زر «تسجيل الخروج». عندها لا نُدخله تلقائياً
  /// بكلمته المحفوظة: من ضغط «خروج» أراد أن يخرج، والكلمة تبقى لتعبئة
  /// الحقول فقط.
  static const _signedOutKey = 'match-edu-signed-out';

  /// آخر جلسة معروفة، ليفتح التطبيق على صاحبه حين لا يصل إلى الخادم.
  static const _sessionCacheKey = 'match_edu_session_cache';
  // المخزن الآمن الوحيد في التطبيق — انظر secure_storage.dart.

  Session? _session;
  bool _ready = false;
  bool _signingIn = false;
  String? _signInError;
  ThemeMode _themeMode = ThemeMode.light;
  AppLanguage _language = AppLanguage.ar;
  String? _activeChild;
  PeriodContext? _period;
  int _periodVersion = 0;
  Map<String, dynamic>? _pageBlocks;
  DateTime _pageBlocksAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// ما حجبته المدرسة عن صاحب الحساب (حجب الصفحات)، أو `null` قبل تحميله.
  Map<String, dynamic>? get pageBlocks => _pageBlocks;

  /// يُحدَّث عند الدخول، ثم مرة في الدقيقة على الأكثر مع التنقّل بين الشاشات
  /// والعودة إلى التطبيق — فيسري حجبٌ جديد دون إعادة تشغيل.
  Future<void> refreshPageBlocks({bool force = false}) async {
    if (_session == null) return;
    if (!force &&
        DateTime.now().difference(_pageBlocksAt) < const Duration(minutes: 1)) {
      return;
    }
    _pageBlocksAt = DateTime.now();
    try {
      _pageBlocks = await api.pageBlocks();
      notifyListeners();
    } catch (_) {
      // بلا اتصال: يبقى آخر ما عُرف.
    }
  }

  Session? get session => _session;

  /// الفترة الدراسية التي يعمل فيها المستخدم (العام والفصل)، أو `null` قبل
  /// تحميلها أو إن تعذّر.
  PeriodContext? get period => _period;

  /// يزيد كلما تغيّرت الفترة، فتُعاد الشاشات المفتوحة تحميل بياناتها.
  int get periodVersion => _periodVersion;

  /// هل تقبل الفترة الحالية التعديل؟ قبل تحميلها نفترض نعم، والخادم يحكم.
  bool get periodWritable => _period?.canWrite ?? true;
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
    unawaited(refreshPageBlocks());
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
      await _cacheSession();
      _lastVerified = DateTime.now();
      notifyListeners();
    } on ApiError catch (e) {
      // الجلسة منتهية فعلاً ⇒ نحاول الدخول بالمحفوظ، ولا نُخرجه إلا إن
      // تعذّر. أي خطأ آخر (شبكة مثلاً) يُترك كما هو.
      if (e.isUnauthorised) {
        _lastVerified = DateTime.fromMillisecondsSinceEpoch(0);
        await handleExpiredSession();
      }
    } catch (_) {
      // انقطاع شبكة عابر: لا شيء نفعله هنا.
    }
  }

  /// كم ينتظر الإقلاع الخادمَ قبل أن يفتح على آخر حساب معروف: شبكة
  /// بطيئة لا تُبقي التطبيق على شاشة التحميل.
  static const _bootNetwork = Duration(seconds: 12);

  /// ترك المستخدم الإقلاع بزر «تسجيل الدخول من جديد»: ما يصل بعدها من
  /// الإقلاع القديم لا يُطبَّق.
  bool _abandoned = false;

  /// الإقلاع لا يعلق أبداً.
  ///
  /// قبل هذا كان أي استثناء أثناء الإقلاع — مخزن آمن تالف على أندرويد
  /// خصوصاً — يوقفه قبل `_ready = true`، والدالة تُستدعى بلا انتظار فلا
  /// يراه أحد: يبقى التطبيق يدور على شاشة التحميل حتى «مسح البيانات».
  /// الآن ينتهي دائماً: بالحساب، أو بآخر حساب معروف، أو بشاشة الدخول.
  Future<void> bootstrap() async {
    try {
      await _bootstrap();
    } catch (e) {
      debugPrint('bootstrap: $e');
      if (!_abandoned) _session = null;
    } finally {
      _lastCheck = DateTime.now();
      _ready = true;
      notifyListeners();
    }
  }

  /// مخرج المستخدم من إقلاع طال: يُمسح ما على الجهاز من جلسة وبيانات
  /// محفوظة ويفتح شاشة الدخول — بدل «مسح بيانات التطبيق» من الإعدادات.
  Future<void> startOver() async {
    _abandoned = true;
    _session = null;
    await secureWipe();
    await api.client.clearSession();
    _ready = true;
    notifyListeners();
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final storedTheme = prefs.getString(_themeKey);
    if (storedTheme == 'dark') _themeMode = ThemeMode.dark;
    if (prefs.getString(_langKey) == 'en') _language = AppLanguage.en;

    await api.client.restore();
    Session? session;
    if (api.client.hasSession) {
      try {
        session = await api.me().timeout(_bootNetwork);
        await _cacheSession();
      } on ApiError catch (e) {
        if (e.isUnauthorised) {
          // الجلسة انتهت على الخادم: نُسقطها، ونحاول الدخول بالمحفوظ أدناه.
          await api.client.clearSession();
        } else {
          // لا اتصال أو الخادم متعطّل: الجلسة لم تُرفض، فلا نُخرج صاحبها.
          // نفتح على آخر حساب معروف، وتُعيد الشاشات المحاولة حين يعود الاتصال.
          // كان أي خطأ هنا يمسح الجلسة، ففتح التطبيق بشبكة ضعيفة يعني
          // شاشة الدخول من جديد.
          session = await _cachedSession();
        }
      } catch (_) {
        session = await _cachedSession();
      }
    }
    // «تذكّر كلمة المرور»: جلسة انتهت أو لا جلسة أصلاً، وصاحب الحساب طلب
    // أن يُتذكَّر — نُدخله بهدوء بدل أن نعرض عليه شاشة الدخول.
    session ??= await _silentSignIn();

    if (_abandoned) return;
    _session = session;
    if (session != null) {
      await _restoreActiveChild(prefs);
      unawaited(Push.init(api));
      unawaited(loadPeriod());
      unawaited(refreshPageBlocks(force: true));
    }
  }

  /// الدخول بكلمة المرور المحفوظة، دون أي أثر على الشاشة.
  ///
  /// لا يعمل إلا إن طلب المستخدم «تذكّر كلمة المرور» ولم يخرج بنفسه. كلمة
  /// مرور رُفضت تُمسح فوراً: تكرار المحاولة بها يقفل الحساب على الخادم بعد
  /// بضع محاولات فاشلة.
  Future<Session?> _silentSignIn() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_signedOutKey) ?? false) return null;
    final saved = await SavedCredentials.read();
    if (saved == null) return null;
    try {
      final session = await api
          .login(saved.email, saved.password)
          .timeout(_bootNetwork);
      await _cacheSession();
      return session;
    } on ApiError catch (e) {
      if (e.isUnauthorised) await SavedCredentials.clear();
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _cacheSession() async {
    final raw = api.lastSessionJson;
    if (raw == null) return;
    try {
      await secureWrite(_sessionCacheKey, jsonEncode(raw));
    } catch (_) {}
  }

  Future<Session?> _cachedSession() async {
    try {
      final raw = await secureRead(_sessionCacheKey);
      if (raw == null || raw.isEmpty) return null;
      return Session.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _forgetSession() async {
    try {
      await secureDelete(_sessionCacheKey);
    } catch (_) {}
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
      await _cacheSession();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_signedOutKey, false);
      await _restoreActiveChild(prefs);
      // وليّ أمر لأكثر من ابن يُسأل عمّن يريد بدل أن يُفتح له الأول صامتاً:
      // من يقرأ علامات ابن وهو يظنّها لآخر لا شيء في الشاشة يصحّح له ظنّه.
      // الابن الواحد لا سؤال فيه، فيُفتح مباشرة.
      if (role == Role.parent && children.length > 1) _activeChild = null;
      unawaited(loadPeriod());
      unawaited(refreshPageBlocks(force: true));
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

  Future<void>? _recovery;
  DateTime _lastVerified = DateTime.fromMillisecondsSinceEpoch(0);

  /// تُستدعى حين يرفض الخادم طلباً أثناء الاستخدام (401/403).
  ///
  /// الرفض لا يعني دائماً أن الجلسة انتهت: 403 تعني أيضاً «هذا الدور لا يرى
  /// هذه الشاشة». كان أي 403 يُخرج المستخدم إلى شاشة الدخول. الآن نتحقّق
  /// أولاً: إن كانت الجلسة سليمة يبقى كما هو، وإن انتهت فعلاً نُدخله
  /// بكلمته المحفوظة إن طلب التذكّر، ولا نُظهر شاشة الدخول إلا حين لا
  /// يبقى طريق آخر.
  ///
  /// طلبات كثيرة قد تُرفض معاً؛ تُعالَج مرة واحدة ويشترك الباقي في نتيجتها.
  Future<void> handleExpiredSession() {
    if (_session == null) return Future.value();
    return _recovery ??= _recover().whenComplete(() => _recovery = null);
  }

  Future<void> _recover() async {
    // تحقّق حديث نجح: الرفض كان صلاحية لا جلسة.
    if (DateTime.now().difference(_lastVerified) <
        const Duration(seconds: 30)) {
      return;
    }
    try {
      _session = await api.me();
      await _cacheSession();
      _lastVerified = DateTime.now();
      _lastCheck = _lastVerified;
      notifyListeners();
      return;
    } on ApiError catch (e) {
      // خلل شبكة عابر لا يُخرج أحداً.
      if (!e.isUnauthorised) return;
    } catch (_) {
      return;
    }

    // انتهت فعلاً.
    await api.client.clearSession();
    final session = await _silentSignIn();
    if (session != null) {
      _session = session;
      _lastVerified = DateTime.now();
      _lastCheck = _lastVerified;
      notifyListeners();
      return;
    }

    await _forgetSession();
    _session = null;
    _pageBlocks = null;
    _activeChild = null;
    _signInError = Strings(_language).errAuth;
    notifyListeners();
  }

  Future<void> signOut() async {
    // قبل إسقاط الجلسة: بعدها لن يقبل الخادم طلب إلغاء التسجيل، ويبقى
    // الجهاز مرتبطاً بالحساب السابق فتصل إشعاراته إلى من يدخل بعده.
    await Push.unregister(api);
    await api.logout();
    // خروج مقصود: لا دخول تلقائي بعده. الكلمة المحفوظة تبقى لتعبئة الحقول.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_signedOutKey, true);
    await _forgetSession();
    _session = null;
    _pageBlocks = null;
    _activeChild = null;
    _period = null;
    AppLock.instance.reset();
    notifyListeners();
  }

  /// يقرأ الفترة الدراسية المختارة. فشلها لا يمنع شيئاً: الشاشات تعمل
  /// بفترة الخادم الافتراضية كما كانت.
  Future<void> loadPeriod() async {
    try {
      _period = await api.academicContext();
      notifyListeners();
    } catch (_) {
      // لا اتصال: تبقى الفترة السابقة إن وُجدت.
    }
  }

  /// يغيّر الفترة على الخادم (محفوظة للمستخدم، فالويب يتبعها أيضاً)، ثم
  /// يعيد تحميل الجلسة والفترة ويطلب من الشاشات إعادة التحميل.
  Future<void> setPeriod({String? academicYear, String? academicTerm}) async {
    await api.setPeriod(academicYear: academicYear, academicTerm: academicTerm);
    try {
      _session = await api.me();
      await _cacheSession();
    } catch (_) {
      // الجلسة كما هي؛ الفترة وحدها تغيّرت.
    }
    _period = await api.academicContext();
    _periodVersion++;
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
