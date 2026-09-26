import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// أمان الحساب: الجلسات المفتوحة وسجل الدخول، مع إمكانية إنهاء الجلسات
/// الأخرى عند الشكّ في وصول غير مصرّح.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  late Future<_SecurityData> _future = _load();
  bool _revoking = false;

  Future<_SecurityData> _load() async {
    final api = context.read<Api>();
    final history = await api.signInHistory();
    // الجلسات النشطة وحالة الجلسة إضافتان مفيدتان؛ فشلهما لا يمنع السجل.
    Map<String, dynamic> sessions = const {};
    Map<String, dynamic> status = const {};
    try {
      sessions = await api.activeSessions();
    } catch (_) {}
    try {
      status = await api.sessionStatus();
    } catch (_) {}
    return _SecurityData(history: history, sessions: sessions, status: status);
  }

  Future<void> _revoke() async {
    final s = Strings.of(context);
    final c = context.c;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          s.endOtherSessions,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        content: Text(
          s.endSessionsWarning,
          style: TextStyle(fontSize: 13, height: 1.7, color: c.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.cancel, style: TextStyle(color: c.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              s.endAction,
              style: TextStyle(color: c.danger, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _revoking = true);
    try {
      await context.read<Api>().revokeOtherSessions();
      if (!mounted) return;
      showAppToast(context, s.otherSessionsEnded);
      setState(() {
        _future = _load();
      });
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _revoking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return RefreshIndicator(
      onRefresh: () async => setState(() {
        _future = _load();
      }),
      child: FutureBuilder<_SecurityData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (_, _) => const Skeleton(height: 76, radius: 16),
            );
          }
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              title: s.cannotLoadSecurity,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }

          final d = snapshot.data!;
          final sessions = d.sessionList;
          final history = d.historyList;
          final failed = d.failedAttempts;

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              // محاولات دخول فاشلة قد تعني أن أحداً يحاول الوصول للحساب.
              if (failed > 0) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.warmSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_rounded, size: 20, color: c.warmFg),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          s.failedAttempts(failed),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: c.warmFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              // انتهاء الجلسة قريباً يفسّر للمستخدم لماذا سيُطلب منه
              // الدخول من جديد، بدل أن يفاجأ بذلك.
              if ((d.remainingMinutes ?? 999) < 30) ...[
                AppCard(
                  radius: 16,
                  padding: const EdgeInsets.all(14),
                  borderColor: c.warm,
                  child: Row(
                    children: [
                      Icon(Icons.timer_rounded, size: 19, color: c.warm),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          s.sessionEndsIn(d.remainingMinutes ?? 0),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (d.lastSignIn.isNotEmpty) ...[
                AppCard(
                  radius: 16,
                  padding: const EdgeInsets.all(15),
                  child: Row(
                    children: [
                      Icon(Icons.login_rounded, size: 19, color: c.primary),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              s.lastSignIn,
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                            const SizedBox(height: 4),
                            Num(
                              d.lastSignIn,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: c.fg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (sessions.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.activeSessionsTitle(sessions.length),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                    ),
                    if (sessions.length > 1)
                      GestureDetector(
                        onTap: _revoking ? null : _revoke,
                        child: Text(
                          s.endOthers,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: c.danger,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final s in sessions) ...[
                  _SessionRow(session: s),
                  const SizedBox(height: 9),
                ],
                const SizedBox(height: 6),
              ],
              Text(
                s.signInLog,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
              const SizedBox(height: 10),
              if (history.isEmpty)
                EmptyState(icon: Icons.history_rounded, title: s.noSignInLog)
              else
                for (final h in history.take(25)) ...[
                  _HistoryRow(entry: h),
                  const SizedBox(height: 9),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session});

  final Map<String, dynamic> session;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final current = session['current'] == true;
    return AppCard(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      borderColor: current ? c.primary : null,
      child: Row(
        children: [
          Icon(
            Icons.devices_rounded,
            size: 18,
            color: current ? c.primary : c.muted,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Num(
                  (session['ip'] ?? session['device'] ?? s.device) as String,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                  ),
                ),
                if (session['lastActivity'] != null ||
                    session['at'] != null) ...[
                  const SizedBox(height: 3),
                  Num(
                    '${session['lastActivity'] ?? session['at']}',
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                ],
              ],
            ),
          ),
          if (current) Pill(s.thisDevice, tone: Tone.primary),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final Map<String, dynamic> entry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final success = entry['success'] == true;
    final logout = (entry['operation'] as String? ?? '') == 'Logout';
    final tone = success ? (logout ? Tone.muted : Tone.success) : Tone.danger;
    final (bg, fg) = c.tone(tone);

    return AppCard(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              logout ? Icons.logout_rounded : Icons.login_rounded,
              size: 15,
              color: fg,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  logout
                      ? s.signOutEvent
                      : (success ? s.signInSuccess : s.failedAttempt),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 3),
                Num(
                  '${entry['at'] ?? ''}',
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ),
          if (entry['ip'] != null)
            Num(
              '${entry['ip']}',
              style: TextStyle(fontSize: 10.5, color: c.muted),
            ),
        ],
      ),
    );
  }
}

class _SecurityData {
  _SecurityData({
    required this.history,
    required this.sessions,
    this.status = const {},
  });

  final Map<String, dynamic> history;
  final Map<String, dynamic> sessions;
  final Map<String, dynamic> status;

  /// الدقائق المتبقية قبل انتهاء الجلسة، أو null إن لم يرسلها الخادم.
  int? get remainingMinutes {
    final s = (status['remainingSeconds'] as num?)?.toInt();
    return s == null ? null : (s / 60).floor();
  }

  List<Map<String, dynamic>> get historyList =>
      ((history['history'] as List?) ?? const []).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get sessionList =>
      ((sessions['sessions'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();

  /// وقت آخر دخول ناجح سابق.
  ///
  /// `lastSignIn` يصل **سجلّاً كاملاً** {id, operation, success, ip, at} لا
  /// نصّاً، وقراءته `as String?` كانت تُسقط الشاشة. ولا تظهر إلا لمن دخل
  /// بنجاح مرّتين على الأقل — فالحساب الجديد يعيد `null` ويمرّ سليماً، وهو
  /// سبب عدم ظهور العطل في الفحص الأول.
  String get lastSignIn {
    final raw = history['lastSignIn'];
    if (raw is Map) return '${raw['at'] ?? ''}';
    if (raw is String) return raw;
    return '';
  }

  int get failedAttempts => (history['failedAttempts'] as num?)?.toInt() ?? 0;
}
