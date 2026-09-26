import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Text;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../api/accounts_api.dart';
import '../../api/api.dart';
import '../../api/client.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

/// إصدار حسابات الدخول بالجملة — للمعلمين والطلاب وأولياء الأمور والسكرتارية.
///
/// الخادم يرسل مع كل شخص إن كان له حساب، ويضيّق الطلاب والأهالي بشعبة: الأوراق
/// توزَّع صفاً صفاً. النتيجة ملف Excel يُفتح على الجهاز، ويبقى جدولها على
/// الشاشة حتى تُغلق — كلمات المرور لا تُحفظ في النظام.
class IssueAccountsScreen extends StatefulWidget {
  const IssueAccountsScreen({super.key});

  @override
  State<IssueAccountsScreen> createState() => _IssueAccountsScreenState();
}

class _IssueAccountsScreenState extends State<IssueAccountsScreen> {
  String _doctype = 'Instructor';
  String? _group;
  String _q = '';
  bool _onlyMissing = false;
  String _mode = 'all';
  final Set<String> _picked = {};
  bool _busy = false;
  Map<String, dynamic>? _result;
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().accountCandidates(_doctype, group: _group);

  void _switchType(String doctype) => setState(() {
    _doctype = doctype;
    _group = null;
    _picked.clear();
    _result = null;
    // Families and pupils: creating the missing logins is the safe default —
    // a working password is not replaced by accident.
    _mode = doctype == 'Instructor' || doctype == 'MS Staff Member'
        ? 'all'
        : 'missing';
    _future = _load();
  });

  Future<void> _openSheet(Map<String, dynamic> res) async {
    try {
      final bytes = base64Decode(res.str('file'));
      final dir = Directory(
        '${(await getTemporaryDirectory()).path}/match_files',
      );
      await dir.create(recursive: true);
      final name = res
          .str('filename', 'accounts.xlsx')
          .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(bytes, flush: true);
      final opened = await OpenFilex.open(file.path);
      if (opened.type != ResultType.done && mounted) {
        showAppToast(
          context,
          L(
            'تم تجهيز الملف، لكن لا يوجد تطبيق يفتح ملفات Excel على الجهاز.',
            'The file is ready, but no app on this device opens Excel files.',
          ).of(context),
        );
      }
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          L('تعذّر حفظ الملف.', 'Could not save the file.').of(context),
        );
      }
    }
  }

  Future<void> _issue() async {
    if (_picked.isEmpty) {
      showAppToast(
        context,
        L(
          'اختر شخصاً واحداً على الأقل',
          'Pick at least one person',
        ).of(context),
      );
      return;
    }
    if (_mode == 'all') {
      final ok = await confirmAction(
        context,
        title: L('إصدار الحسابات؟', 'Issue the accounts?').of(context),
        body: L(
          'من له حساب تتوقف كلمة مروره الحالية ويحتاج الجديدة. حسابات مدير النظام لا تُمَسّ.',
          'Existing passwords stop working. Administrator accounts are never touched.',
        ).of(context),
        confirm: L('إصدار', 'Issue').of(context),
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final res = await context.read<Api>().issueAccounts(
        _doctype,
        _picked.toList(),
        mode: _mode,
      );
      if (!mounted) return;
      setState(() => _result = res);
      await _openSheet(res);
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final admin = context.watch<AppState>().role == Role.admin;
    final types = [
      ('Instructor', L('المعلمون', 'Teachers')),
      ('Student', L('الطلاب', 'Pupils')),
      ('Guardian', L('أولياء الأمور', 'Parents')),
      if (admin) ('MS Staff Member', L('السكرتارية', 'Secretaries')),
    ];
    return Column(
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: [
              for (final (dt, label) in types)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 7),
                  child: ChoiceChip(
                    label: Text(label.of(context)),
                    selected: _doctype == dt,
                    onSelected: (_) => _switchType(dt),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _result != null ? _results(context) : _picker(context, c),
        ),
      ],
    );
  }

  Widget _picker(BuildContext context, AppColors c) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 6,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, _) => const Skeleton(height: 50, radius: 13),
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: Strings.of(context).errGeneric,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }
        final d = snap.data!;
        final groups = d.objs('groups');
        final people = d.objs('people').where((p) {
          if (_onlyMissing && p.flag('hasAccount')) return false;
          final q = _q.trim();
          return q.isEmpty ||
              p.str('name').contains(q) ||
              p.str('hint').contains(q);
        }).toList();
        final allShown =
            people.isNotEmpty &&
            people.every((p) => _picked.contains(p.str('id')));
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                children: [
                  if (groups.isNotEmpty)
                    DropdownButtonFormField<String?>(
                      initialValue: _group,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: L('الشعبة', 'Section').of(context),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(
                            L('كل الشعب', 'All sections').of(context),
                          ),
                        ),
                        for (final g in groups)
                          DropdownMenuItem(
                            value: g.str('id'),
                            child: Text(g.str('label')),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        _group = v;
                        _future = _load();
                      }),
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    onChanged: (v) => setState(() => _q = v),
                    decoration: InputDecoration(
                      hintText: L(
                        'ابحث بالاسم…',
                        'Search by name…',
                      ).of(context),
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Checkbox(
                        value: _onlyMissing,
                        onChanged: (v) =>
                            setState(() => _onlyMissing = v ?? false),
                      ),
                      Expanded(
                        child: Text(
                          L(
                            'بلا حساب فقط',
                            'Without an account only',
                          ).of(context),
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          for (final p in people) {
                            allShown
                                ? _picked.remove(p.str('id'))
                                : _picked.add(p.str('id'));
                          }
                        }),
                        child: Text(
                          allShown
                              ? L('إلغاء التحديد', 'Clear').of(context)
                              : L('تحديد الكل', 'Select all').of(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: people.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 40),
                        EmptyState(
                          icon: Icons.people_outline_rounded,
                          title: L('لا أحد', 'Nobody').of(context),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      itemCount: people.length,
                      itemBuilder: (context, i) {
                        final p = people[i];
                        final id = p.str('id');
                        return CheckboxListTile(
                          value: _picked.contains(id),
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (v) => setState(
                            () => v == true
                                ? _picked.add(id)
                                : _picked.remove(id),
                          ),
                          title: Text(
                            p.str('name'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: c.fg),
                          ),
                          subtitle: p.str('hint').isEmpty
                              ? null
                              : Text(
                                  p.str('hint'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: c.muted,
                                  ),
                                ),
                          secondary: p.flag('hasAccount')
                              ? Text(
                                  L('لديه حساب', 'Has one').of(context),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: c.muted,
                                  ),
                                )
                              : Pill(
                                  L('بلا حساب', 'None').of(context),
                                  tone: Tone.warm,
                                ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
              child: Column(
                children: [
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'missing',
                        label: Text(
                          L('الناقصة فقط', 'Missing only').of(context),
                        ),
                      ),
                      ButtonSegment(
                        value: 'all',
                        label: Text(
                          L('الناقصة + تجديد', 'Missing + renew').of(context),
                        ),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (v) => setState(() => _mode = v.first),
                  ),
                  const SizedBox(height: 8),
                  PrimaryButton(
                    label:
                        '${L('إصدار وتنزيل Excel', 'Issue and download Excel').of(context)} (${_picked.length})',
                    icon: Icons.key_rounded,
                    loading: _busy,
                    onPressed: _busy ? null : _issue,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _results(BuildContext context) {
    final c = context.c;
    final r = _result!;
    final rows = r.objs('rows');
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              Pill(
                '${L('جديد', 'New').of(context)}: ${r.integer('created')}',
                tone: Tone.success,
              ),
              Pill(
                '${L('تجديد', 'Renewed').of(context)}: ${r.integer('reset')}',
                tone: Tone.info,
              ),
              if (r.integer('skipped') > 0)
                Pill(
                  '${L('لم يُغيَّر', 'Unchanged').of(context)}: ${r.integer('skipped')}',
                  tone: Tone.muted,
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 7),
            itemBuilder: (context, i) {
              final x = rows[i];
              return AppCard(
                radius: 13,
                padding: const EdgeInsets.all(11),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            x.str('name'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: c.fg,
                            ),
                          ),
                          if (x.str('hint').isNotEmpty ||
                              x.str('note').isNotEmpty)
                            Text(
                              [
                                x.str('hint'),
                                x.str('note'),
                              ].where((v) => v.isNotEmpty).join(' · '),
                              style: TextStyle(fontSize: 10.5, color: c.muted),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Num(
                          x.str('username', '—'),
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                        Num(
                          x.str('password', '—'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _result = null;
                    _picked.clear();
                    _future = _load();
                  }),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(L('تم', 'Done').of(context)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _openSheet(r),
                  icon: const Icon(Icons.download_rounded),
                  label: Text(
                    L('فتح الملف مرة أخرى', 'Open again').of(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
