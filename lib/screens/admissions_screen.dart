import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/paged_list.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';
import '../api/accounts_api.dart';
import '../widgets/teacher_kit.dart';
import 'staff/applicant_form.dart';

/// طلبات الالتحاق ومسار القبول.
///
/// الانتقالات المسموحة يحدّدها الباك اند (`allowedMoves`)، فلا تعرض
/// الشاشة إلا ما يقبله فعلاً — وهذا يمنع محاولات فاشلة على سجلات حقيقية.
class AdmissionsScreen extends StatefulWidget {
  const AdmissionsScreen({super.key});

  @override
  State<AdmissionsScreen> createState() => _AdmissionsScreenState();
}

class _AdmissionsScreenState extends State<AdmissionsScreen> {
  GlobalKey<PagedListState<ApplicantRow>> _listKey = GlobalKey();
  String? _status;
  Map<String, dynamic> _counts = const {};

  void _setStatus(String? value) {
    if (value == _status) return;
    setState(() {
      _status = value;
      // مفتاح جديد ⇒ حالة جديدة ⇒ تحميل من الصفحة الأولى بالفلتر الجديد.
      _listKey = GlobalKey();
    });
  }

  /// دالّة لا ثابتاً: التسميات تُحلّ وفق لغة الشاشة.
  static List<(String?, String)> _statusesFor(Strings s) => [
    (null, s.all),
    ('Applied', s.applied),
    ('Approved', s.approved),
    ('Admitted', s.admitted),
    ('Rejected', s.rejected),
  ];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final api = context.read<Api>();

    final list = PagedList<ApplicantRow>(
      // GlobalKey ليتمكّن الكرت من طلب إعادة التحميل بعد تغيير الحالة.
      // ونعيد إنشاءه عند تبديل الفلتر حتى تبدأ القائمة من الصفحة الأولى.
      key: _listKey,
      searchHint: s.searchByNameOrId,
      emptyTitle: s.noApplications,
      errorTitle: s.cannotLoadApplications,
      header: SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          itemCount: _statusesFor(s).length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final (value, label) = _statusesFor(s)[i];
            final active = value == _status;
            final n = value == null ? null : (_counts[value] as num?)?.toInt();
            return GestureDetector(
              onTap: () => _setStatus(value),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? c.primary : c.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: active ? c.primary : c.border),
                ),
                child: Text(
                  n != null && n > 0 ? '$label ($n)' : label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : c.fg,
                  ),
                ),
              ),
            );
          },
        ),
      ),
      fetch: (page, search) async {
        final r = await api.listApplicants(
          page: page,
          search: search,
          status: _status,
        );
        // العدّادات تصل مع الصفحة الأولى؛ نحدّثها بعد البناء تفادياً
        // لاستدعاء setState أثناء البناء الحالي.
        if (page == 1 && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _counts = r.counts);
          });
        }
        return (items: r.items, total: r.total);
      },
      itemBuilder: (context, a) => _ApplicantCard(
        applicant: a,
        onChanged: () => _listKey.currentState?.reload(),
      ),
    );
    return Stack(
      children: [
        Positioned.fill(child: list),
        Positioned(
          bottom: 18,
          left: 18,
          child: FilledButton.icon(
            onPressed: () async {
              final saved = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const ApplicantFormScreen()),
              );
              if (saved == true) _listKey.currentState?.reload();
            },
            icon: const Icon(Icons.add_rounded),
            label: Text(L('طلب جديد', 'New application').of(context)),
          ),
        ),
      ],
    );
  }
}

class _ApplicantCard extends StatelessWidget {
  const _ApplicantCard({required this.applicant, required this.onChanged});

  final ApplicantRow applicant;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(14),
      onTap: () async {
        final changed = await showAppSheet<bool>(
          context,
          child: _ApplicantSheet(applicant: applicant),
        );
        if (changed == true) onChanged();
      },
      child: Row(
        children: [
          Monogram(applicant.initials, size: 42, fontSize: 13),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  applicant.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    applicant.program,
                    applicant.appliedOn,
                  ].where((v) => v != null && v.isNotEmpty).join(' · ').bidi,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Pill(applicant.statusLabel, tone: toneFromName(_tone)),
        ],
      ),
    );
  }

  /// الباك اند يرسل النبرة جاهزة؛ نحوّل `warning` لتسميتنا `warm`.
  String get _tone =>
      applicant.statusTone == 'warning' ? 'warm' : applicant.statusTone;
}

/// تفاصيل الطلب مع الإجراءات المسموحة فقط.
class _ApplicantSheet extends StatefulWidget {
  const _ApplicantSheet({required this.applicant});

  final ApplicantRow applicant;

  @override
  State<_ApplicantSheet> createState() => _ApplicantSheetState();
}

class _ApplicantSheetState extends State<_ApplicantSheet> {
  late Future<Map<String, dynamic>> _future = context.read<Api>().getApplicant(
    widget.applicant.id,
  );
  bool _busy = false;

  static Map<String, String> _labelsFor(Strings s) => {
    'Applied': s.applied,
    'Approved': s.approved,
    'Rejected': s.rejected,
    'Admitted': s.admitted,
  };

  Future<void> _move(String to) async {
    final s = Strings.of(context);
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await context.read<Api>().transitionApplicant(widget.applicant.id, to);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(context, s.movedToDone(_labelsFor(s)[to] ?? to));
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showAppToast(context, e.displayIn(context.isArabic));
      }
    }
  }

  /// التسجيل ينشئ الطالب وحساباته — إجراء لا رجعة فيه، فنؤكّده أولاً.
  Future<void> _admit() async {
    final s = Strings.of(context);
    if (_busy) return;
    final c = context.c;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          s.admitStudent,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        content: Text(
          s.admitWarning + s.cannotUndo,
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
              s.admit,
              style: TextStyle(color: c.primary, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final data = await context.read<Api>().admitApplicant(
        widget.applicant.id,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      // كلمات المرور تُقرأ مرة واحدة فقط، فنعرضها فوراً.
      await showAppSheet<void>(context, child: _CredentialsSheet(data: data));
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showAppToast(context, e.displayIn(context.isArabic));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: widget.applicant.name),
          const SizedBox(height: 13),
          Flexible(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    error: snapshot.error,
                    title: s.cannotLoadApplication,
                    onRetry: () => setState(() {
                      _future = context.read<Api>().getApplicant(
                        widget.applicant.id,
                      );
                    }),
                  );
                }
                final d = snapshot.data ?? const <String, dynamic>{};
                final moves = ((d['allowedMoves'] as List?) ?? const [])
                    .cast<String>();
                final editable =
                    d['status'] != 'Admitted' && d['student'] == null;
                return ListView(
                  shrinkWrap: true,
                  children: [
                    _Row(label: s.status, value: widget.applicant.statusLabel),
                    if (widget.applicant.idNumber != null)
                      _Row(
                        label: s.idNumber,
                        value: widget.applicant.idNumber!,
                      ),
                    if (widget.applicant.program != null)
                      _Row(label: s.grade, value: widget.applicant.program!),
                    if (widget.applicant.appliedOn != null)
                      _Row(
                        label: s.appliedOn,
                        value: widget.applicant.appliedOn!,
                      ),
                    if (widget.applicant.mobile != null)
                      _Row(label: s.mobile, value: widget.applicant.mobile!),
                    if (widget.applicant.email != null)
                      _Row(label: s.email, value: widget.applicant.email!),
                    if (editable) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final saved = await Navigator.of(context)
                                    .push<bool>(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ApplicantFormScreen(detail: d),
                                      ),
                                    );
                                if (saved == true && context.mounted) {
                                  Navigator.of(context).pop(true);
                                }
                              },
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: Text(L('تعديل الطلب', 'Edit').of(context)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.danger,
                            ),
                            onPressed: () async {
                              final ok = await confirmAction(
                                context,
                                title: L(
                                  'حذف الطلب؟',
                                  'Delete the application?',
                                ).of(context),
                                confirm: L('حذف', 'Delete').of(context),
                                danger: true,
                              );
                              if (!ok || !context.mounted) return;
                              final res = await runAction(
                                context,
                                () => context.read<Api>().deleteApplicant(
                                  widget.applicant.id,
                                ),
                              );
                              if (res != null && context.mounted) {
                                Navigator.of(context).pop(true);
                              }
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            label: Text(L('حذف', 'Delete').of(context)),
                          ),
                        ],
                      ),
                    ],
                    if (moves.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        s.availableActions,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final m in moves) ...[
                        if (m == 'Admitted')
                          PrimaryButton(
                            label: s.admitStudent,
                            icon: Icons.how_to_reg_rounded,
                            color: c.success,
                            loading: _busy,
                            onPressed: _admit,
                          )
                        else
                          PrimaryButton(
                            label: s.movedTo(_labelsFor(s)[m] ?? m),
                            color: m == 'Rejected' ? c.danger : c.primary,
                            loading: _busy,
                            onPressed: () => _move(m),
                          ),
                        const SizedBox(height: 9),
                      ],
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// بيانات الدخول بعد التسجيل — تظهر مرة واحدة فقط.
class _CredentialsSheet extends StatelessWidget {
  const _CredentialsSheet({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final accounts = <Map<String, dynamic>>[
      if (data['student'] is Map) data['student'] as Map<String, dynamic>,
      ...(((data['guardians'] ?? data['accounts']) as List?) ?? const [])
          .cast<Map<String, dynamic>>(),
    ];
    final text = accounts
        .map(
          (a) =>
              '${a['label'] ?? a['role'] ?? ''}\n'
              '${a['username'] ?? a['email'] ?? ''}\n'
              '${a['password'] ?? ''}',
        )
        .join('\n\n');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(
          title: s.admittedTitle,
          action: GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: text));
              showAppToast(context, s.credentialsCopied);
            },
            child: Icon(Icons.copy_rounded, size: 19, color: c.primary),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: c.warmSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.info_rounded, size: 18, color: c.warmFg),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  s.passwordsShownOnce,
                  style: TextStyle(fontSize: 12, height: 1.6, color: c.warmFg),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        if (accounts.isEmpty)
          Text(
            s.studentRecordCreated,
            style: TextStyle(fontSize: 13, color: c.muted),
          )
        else
          for (final a in accounts) ...[
            AppCard(
              radius: 15,
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (a['label'] ?? a['role'] ?? a['name'] ?? s.account)
                        as String,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          '${a['username'] ?? a['email'] ?? ''}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            color: c.fg,
                          ),
                        ),
                        SelectableText(
                          '${a['password'] ?? ''}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
