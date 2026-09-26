import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/accounts_api.dart';
import '../../api/api.dart';
import '../../api/client.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/account_card.dart';
import '../../widgets/kit.dart';
import '../../widgets/record_attachments.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  return parts.take(2).map((p) => p.characters.first).join();
}

/// ملفات السكرتارية — لمدير المدرسة وحده. كل سكرتير له ملف (بياناته
/// ووثائقه) وحساب دخول يُنشأ أو تُجدَّد كلمة مروره من هنا.
class SecretariesScreen extends StatefulWidget {
  const SecretariesScreen({super.key});

  @override
  State<SecretariesScreen> createState() => _SecretariesScreenState();
}

class _SecretariesScreenState extends State<SecretariesScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() => context.read<Api>().staffList();

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _open(Map<String, dynamic>? staff) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => staff == null
            ? const StaffFormScreen()
            : SecretaryFileScreen(id: staff.str('id')),
      ),
    );
    if (changed == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, _) => const Skeleton(height: 74, radius: 16),
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: Strings.of(context).errGeneric,
            onRetry: _reload,
          );
        }
        final list = snap.data!;
        return Stack(
          children: [
            RefreshIndicator(
              onRefresh: () async => _reload(),
              child: list.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 60),
                        EmptyState(
                          icon: Icons.support_agent_rounded,
                          title: L(
                            'لا يوجد سكرتارية',
                            'No secretaries',
                          ).of(context),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 92),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final st = list[i];
                        final acc = st['account'] is Map
                            ? st.obj('account')
                            : null;
                        return AppCard(
                          radius: 16,
                          padding: const EdgeInsets.all(13),
                          onTap: () => _open(st),
                          child: Row(
                            children: [
                              Monogram(_initials(st.str('fullName')), size: 42),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      st.str('fullName'),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: c.fg,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    acc == null
                                        ? Text(
                                            L(
                                              'بلا حساب دخول',
                                              'No sign-in account',
                                            ).of(context),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: c.warm,
                                            ),
                                          )
                                        : Num(
                                            acc.str('username'),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: c.muted,
                                            ),
                                          ),
                                  ],
                                ),
                              ),
                              Pill(
                                st.str('status') == 'Active'
                                    ? L('نشِط', 'Active').of(context)
                                    : L('غير نشِط', 'Inactive').of(context),
                                tone: st.str('status') == 'Active'
                                    ? Tone.success
                                    : Tone.muted,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            Positioned(
              bottom: 18,
              left: 18,
              child: Material(
                color: c.primary,
                borderRadius: BorderRadius.circular(18),
                elevation: 6,
                shadowColor: c.primary.withValues(alpha: 0.4),
                child: InkWell(
                  onTap: () => _open(null),
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 14,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.person_add_rounded,
                          size: 19,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          L('إضافة سكرتير/ة', 'Add secretary').of(context),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// ملف سكرتير: بياناته، حساب دخوله، ووثائقه.
class SecretaryFileScreen extends StatefulWidget {
  const SecretaryFileScreen({super.key, required this.id});

  final String id;

  @override
  State<SecretaryFileScreen> createState() => _SecretaryFileScreenState();
}

class _SecretaryFileScreenState extends State<SecretaryFileScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  bool _changed = false;

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().staffMember(widget.id);

  Future<void> _edit(Map<String, dynamic> st) async {
    final saved = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => StaffFormScreen(staff: st)));
    if (saved == true && mounted) {
      _changed = true;
      setState(() {
        _future = _load();
      });
    }
  }

  Future<void> _delete(Map<String, dynamic> st) async {
    final ok = await confirmAction(
      context,
      title: L('حذف الملف؟', 'Delete this file?').of(context),
      body: L(
        'يُحذف الملف ومرفقاته، ويُعطَّل حساب الدخول.',
        'The file and its documents are removed and the login is switched off.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<Api>().deleteStaff(st.str('id'));
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          final st = snap.data;
          return TeacherPage(
            title:
                st?.str('fullName') ??
                L('ملف السكرتير', 'Secretary').of(context),
            actions: [
              if (st != null) ...[
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(st),
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                  onPressed: () => _delete(st),
                ),
              ],
            ],
            body: snap.connectionState == ConnectionState.waiting
                ? const Center(child: CircularProgressIndicator())
                : snap.hasError
                ? ErrorView(
                    error: snap.error,
                    title: Strings.of(context).errGeneric,
                    onRetry: () => setState(() {
                      _future = _load();
                    }),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
                    children: [
                      AppCard(
                        radius: 16,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (label, key) in [
                              (L('المسمى الوظيفي', 'Job title'), 'jobTitle'),
                              (L('الهاتف', 'Phone'), 'phone'),
                              (L('البريد الإلكتروني', 'Email'), 'email'),
                              (L('رقم الهوية', 'ID number'), 'nationalId'),
                              (
                                L('تاريخ الميلاد', 'Date of birth'),
                                'dateOfBirth',
                              ),
                              (L('تاريخ التعيين', 'Joined'), 'joiningDate'),
                              (
                                L('المؤهل العلمي', 'Qualification'),
                                'qualification',
                              ),
                              (L('العنوان', 'Address'), 'address'),
                              (L('ملاحظات', 'Notes'), 'notes'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(bottom: 9),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 110,
                                      child: Text(
                                        label.of(context),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: c.muted,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Num(
                                        st!.str(key).isEmpty
                                            ? '—'
                                            : st.str(key),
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      AccountCard(doctype: 'MS Staff Member', name: widget.id),
                      const SizedBox(height: 12),
                      RecordAttachments(
                        doctype: 'MS Staff Member',
                        name: widget.id,
                        title: L('الوثائق', 'Documents'),
                        emptyHint: L(
                          'عقد العمل، صورة الهوية، الشهادات…',
                          'Contract, ID copy, certificates…',
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

/// إضافة سكرتير أو تعديل ملفه. الملف الجديد يمكن أن يُنشأ حسابه معه.
class StaffFormScreen extends StatefulWidget {
  const StaffFormScreen({super.key, this.staff});

  final Map<String, dynamic>? staff;

  @override
  State<StaffFormScreen> createState() => _StaffFormScreenState();
}

class _StaffFormScreenState extends State<StaffFormScreen> {
  static const _fields = [
    'fullName',
    'jobTitle',
    'phone',
    'email',
    'nationalId',
    'dateOfBirth',
    'joiningDate',
    'qualification',
    'address',
    'notes',
  ];
  late final Map<String, TextEditingController> _c = {
    for (final f in _fields)
      f: TextEditingController(
        text: widget.staff?.str(f) ?? (f == 'jobTitle' ? 'سكرتير/ة' : ''),
      ),
  };
  late String _status = widget.staff?.str('status', 'Active') ?? 'Active';
  late String _gender = widget.staff?.str('gender') ?? '';
  bool _createAccount = true;
  bool _saving = false;

  @override
  void dispose() {
    for (final x in _c.values) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_c['fullName']!.text.trim().isEmpty) {
      showAppToast(
        context,
        L('الاسم الكامل مطلوب', 'A name is required').of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final payload = {
      if (widget.staff != null) 'id': widget.staff!.str('id'),
      for (final f in _fields) f: _c[f]!.text.trim(),
      'status': _status,
      'gender': _gender,
      if (widget.staff == null) 'createAccount': _createAccount ? 1 : 0,
    };
    try {
      final res = await context.read<Api>().saveStaff(payload);
      if (!mounted) return;
      if (res['credentials'] is Map) {
        await showCredentials(context, res.obj('credentials'));
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String key, L label, {TextInputType? keyboard, String? hint}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FieldLabel(label.of(context)),
          AppTextField(controller: _c[key], keyboard: keyboard, hint: hint),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return TeacherPage(
      title: widget.staff == null
          ? L('سكرتير/ة جديد', 'New secretary').of(context)
          : L('تعديل الملف', 'Edit file').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
        children: [
          _field('fullName', L('الاسم الكامل', 'Full name')),
          _field('jobTitle', L('المسمى الوظيفي', 'Job title')),
          FieldLabel(L('الجنس', 'Gender').of(context)),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'Male',
                label: Text(L('ذكر', 'Male').of(context)),
              ),
              ButtonSegment(
                value: 'Female',
                label: Text(L('أنثى', 'Female').of(context)),
              ),
            ],
            emptySelectionAllowed: true,
            selected: {if (_gender.isNotEmpty) _gender},
            onSelectionChanged: (v) =>
                setState(() => _gender = v.isEmpty ? '' : v.first),
          ),
          _field('phone', L('الهاتف', 'Phone'), keyboard: TextInputType.phone),
          _field(
            'email',
            L('البريد الإلكتروني', 'Email'),
            keyboard: TextInputType.emailAddress,
          ),
          _field('nationalId', L('رقم الهوية', 'ID number')),
          _field(
            'dateOfBirth',
            L('تاريخ الميلاد', 'Date of birth'),
            hint: 'YYYY-MM-DD',
          ),
          _field(
            'joiningDate',
            L('تاريخ التعيين', 'Joined'),
            hint: 'YYYY-MM-DD',
          ),
          _field('qualification', L('المؤهل العلمي', 'Qualification')),
          _field('address', L('العنوان', 'Address')),
          _field('notes', L('ملاحظات', 'Notes')),
          const SizedBox(height: 10),
          SwitchRow(
            title: L('نشِط', 'Active').of(context),
            subtitle: L(
              'غير النشِط لا يستطيع تسجيل الدخول.',
              'An inactive secretary cannot sign in.',
            ).of(context),
            value: _status == 'Active',
            onChanged: (v) =>
                setState(() => _status = v ? 'Active' : 'Inactive'),
          ),
          if (widget.staff == null)
            SwitchRow(
              title: L(
                'إنشاء حساب دخول الآن',
                'Create a sign-in account now',
              ).of(context),
              subtitle: L(
                'يظهر اسم المستخدم وكلمة المرور بعد الحفظ مرة واحدة.',
                'The username and password are shown once after saving.',
              ).of(context),
              value: _createAccount,
              onChanged: (v) => setState(() => _createAccount = v),
            ),
        ],
      ),
    );
  }
}
