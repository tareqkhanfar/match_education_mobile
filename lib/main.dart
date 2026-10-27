import 'dart:async' show Timer, unawaited;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'api/api.dart';
import 'api/client.dart';
import 'api/logger.dart';
import 'config.dart';
import 'l10n/strings.dart';
import 'models/models.dart';
import 'screens/change_password_screen.dart';
import 'screens/child_picker_screen.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'state/app_state.dart';
import 'state/background_poll.dart';
import 'state/notifications.dart';
import 'state/server_settings.dart';
import 'theme/tokens.dart';
import 'state/app_lock.dart';

Future<void> main() async {
  // نلتقط كل استثناء غير متوقّع بدل أن يظهر للمستخدم شريط أحمر أو شاشة
  // رمادية. في الإصدار نكتفي بتسجيله؛ في التصحيح نُظهره كالمعتاد.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _logCrash(details.exception, details.stack);
  };
  // أخطاء المنصّة خارج شجرة الودجات (قنوات أصلية، مؤقّتات).
  PlatformDispatcher.instance.onError = (error, stack) {
    _logCrash(error, stack);
    return true;
  };

  WidgetsFlutterBinding.ensureInitialized();

  final logger = ApiLogger();
  final client = ApiClient(baseUrl: kApiBase, logger: logger);
  final api = Api(client);

  // The stored server URL has to be in place before the session lookup runs,
  // otherwise the first call would go to the build-time default.
  final settings = ServerSettings(onChanged: (url) => client.baseUrl = url);
  await settings.load();

  // الإشعارات تُهيَّأ قبل رسم أي شاشة: المهمة الخلفية قد تُوقظ التطبيق قبل
  // أن يراه أحد، وقناة غير منشأة تعني إشعاراً يُرمى بصمت.
  await Notifications.init();
  await BackgroundPoll.start();
  await AppLock.instance.load();

  final appState = AppState(api: api);
  // ربط انتهاء الجلسة بالحالة: أي 401 أثناء الاستخدام يعيد المستخدم
  // لشاشة الدخول برسالة واضحة بدل أخطاء متكرّرة.
  client.onSessionExpired = appState.handleExpiredSession;
  unawaited(appState.bootstrap());

  runApp(
    MultiProvider(
      providers: [
        Provider<Api>.value(value: api),
        ChangeNotifierProvider<ApiLogger>.value(value: logger),
        ChangeNotifierProvider<ServerSettings>.value(value: settings),
        ChangeNotifierProvider<AppState>.value(value: appState),
      ],
      child: const MatchEducationApp(),
    ),
  );
}

/// مكان واحد لتسجيل الأعطال — يسهل ربطه لاحقاً بخدمة مثل Crashlytics.
void _logCrash(Object error, StackTrace? stack) {
  debugPrint('CRASH: $error');
  if (stack != null) debugPrint(stack.toString());
}

class MatchEducationApp extends StatelessWidget {
  const MatchEducationApp({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    return MaterialApp(
      title: 'Match Education',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(Brightness.light),
      darkTheme: AppTheme.build(Brightness.dark),
      themeMode: app.themeMode,
      // ضغطة على أي فراغ تُخفي الكيبورد. على iOS لا يوجد زر «رجوع» يُغلقه،
      // فبدون هذا يبقى الحقل مركَّزاً والكيبورد مفتوحاً يحجب نصف الشاشة.
      // `translucent` تُبقي الأزرار والحقول تستقبل ضغطاتها كالمعتاد.
      builder: (context, child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child ?? const SizedBox.shrink(),
      ),
      locale: app.locale,
      supportedLocales: Strings.supportedLocales,
      localizationsDelegates: const [
        StringsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // الاتجاه يتبع اللغة: `Directionality` تُستنتج من الـ locale، فلا
      // نفرض RTL يدوياً كما كان.
      home: const _Root(),
    );
  }
}

/// جذر الواجهة، ويحرس القفل.
///
/// `StatefulWidget` لا `Stateless` لأنه يراقب دورة حياة التطبيق: العودة من
/// الخلفية هي اللحظة التي يجب أن يُعاد فيها القفل، وهي أيضاً اللحظة التي
/// يناول فيها أحدهم هاتفه لغيره.
class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> with WidgetsBindingObserver {
  final _lock = AppLock.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lock.addListener(_onLock);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lock.removeListener(_onLock);
    super.dispose();
  }

  void _onLock() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `paused` لا `inactive`: الأخيرة تقع عند كل نافذة نظام عابرة — إشعار
    // منسدل، مكالمة، حتى نافذة البصمة نفسها — فالقفل عندها يمنع المستخدم
    // من فتح تطبيقه أبداً.
    if (state == AppLifecycleState.paused) _lock.relock();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    // Hold the splash until the stored session has been checked, so a
    // returning user never sees the login screen flash past.
    if (!app.ready) return const _Splash();
    if (!app.signedIn) return const LoginScreen();
    // بوّابة إجبارية: الحساب ما زال على كلمة المرور التي أصدرتها المدرسة،
    // فلا يُسمح بالدخول للتطبيق قبل تغييرها — كما يفعل الويب.
    if (app.session?.mustChangePassword == true) {
      return const ChangePasswordScreen(forced: true);
    }
    // القفل يحجب الواجهة ولا يُنهي الجلسة: صاحب الهاتف يفتح ببصمته ويجد
    // نفسه حيث كان.
    if (_lock.locked) return const LockScreen();
    // وليّ أمر لم يختر ابناً بعد: لا شاشة في التطبيق تعني شيئاً قبل أن
    // نعرف عمّن تتحدّث. الابن الواحد يُختار تلقائياً فلا تظهر هذه الشاشة.
    if (app.role == Role.parent &&
        app.activeChild == null &&
        app.children.length > 1) {
      return const ChildPickerScreen();
    }
    return const AppShell();
  }
}

/// شاشة التحميل. إن طال الانتظار تعرض مخرجاً: «تسجيل الدخول من جديد» يمسح
/// ما على الجهاز من جلسة ويفتح شاشة الدخول — بدل أن يبقى المستخدم يدور حتى
/// يمسح بيانات التطبيق من إعدادات أندرويد.
class _Splash extends StatefulWidget {
  const _Splash();

  @override
  State<_Splash> createState() => _SplashState();
}

class _SplashState extends State<_Splash> {
  bool _slow = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 12), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      backgroundColor: c.sidebar,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Image.asset(
                  'assets/brand/app-logo.png',
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: c.warm),
              ),
              if (_slow) ...[
                const SizedBox(height: 22),
                Text(
                  L(
                    'يستغرق التحميل وقتاً أطول من المعتاد.',
                    'This is taking longer than usual.',
                  ).of(context),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => context.read<AppState>().startOver(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
                  ),
                  child: Text(
                    L('تسجيل الدخول من جديد', 'Sign in again').of(context),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
