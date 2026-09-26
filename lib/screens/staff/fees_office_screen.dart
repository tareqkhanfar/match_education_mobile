import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/student_picker.dart';
import '../../widgets/teacher_kit.dart';
import '../statement_screen.dart';
import '../../widgets/bidi_text.dart';

extension OfficeFeesApi on Api {
  /// `{items, total, summary, filter_options}` — تشمل المسودات للإدارة.
  Future<Map<String, dynamic>> officeFees({
    String? status,
    String? program,
    String? student,
    int page = 1,
  }) async => asMap(
    await client.get<dynamic>('fees.list_fees', {
      'status': ?status,
      'program': ?program,
      'student': ?student,
      'page': '$page',
      'page_size': '25',
    }),
  );

  /// `{months: [{month, billed, collected, outstanding}], by_status}`.
  Future<Map<String, dynamic>> collectionReport() async =>
      asMap(await client.get<dynamic>('fees.collection_report'));

  /// الفاتورة ببنودها.
  Future<Map<String, dynamic>> feeDetail(String invoice) async =>
      asMap(await client.get<dynamic>('fees.fee_detail', {'fees': invoice}));

  Future<List<Map<String, dynamic>>> feePayments(String invoice) async =>
      asMaps(
        await client.get<dynamic>('fees.list_payments', {'fees': invoice}),
      );

  /// `{structures, categories, modes, companies}`.
  Future<Map<String, dynamic>> feeFormOptions() async =>
      asMap(await client.get<dynamic>('fees.fee_form_options'));

  /// سند قبض حقيقي في الدفاتر: `{paid, outstanding, status, payment}`.
  Future<Map<String, dynamic>> recordPayment({
    required String invoice,
    required double amount,
    String? mode,
    String? reference,
  }) async => asMap(
    await client.post<dynamic>('fees.record_payment', {
      'fees': invoice,
      'amount': amount,
      'mode_of_payment': ?mode,
      if (reference != null && reference.isNotEmpty) 'reference_no': reference,
    }),
  );

  /// هياكل الرسوم مع المقترح لصفّ الطالب وعامه.
  Future<Map<String, dynamic>> structureOptions(String student) async => asMap(
    await client.get<dynamic>('billing.structure_options', {
      'student': student,
    }),
  );

  Future<Map<String, dynamic>> structurePreview(String structure) async =>
      asMap(
        await client.get<dynamic>('billing.structure_preview', {
          'fee_structure': structure,
        }),
      );

  Future<List<Map<String, dynamic>>> studentEnrollments(String student) async =>
      asMaps(
        await client.get<dynamic>('billing.student_enrollments', {
          'student': student,
        }),
      );

  /// حفظ فاتورة (مسودة حين `submit: 0`) — يعيد الفاتورة.
  Future<Map<String, dynamic>> invoiceStudent(
    Map<String, dynamic> vars,
  ) async => asMap(await client.post<dynamic>('billing.invoice_student', vars));

  Future<Map<String, dynamic>> submitInvoice(String invoice) async => asMap(
    await client.post<dynamic>('billing.submit_invoice', {'invoice': invoice}),
  );

  /// المعتمدة تُلغى بقيود عكسية، والمسودة تُحذف.
  Future<Map<String, dynamic>> cancelInvoice(String invoice) async => asMap(
    await client.post<dynamic>('billing.cancel_invoice', {'invoice': invoice}),
  );
}

const _monthsAr = [
  'كانون الثاني',
  'شباط',
  'آذار',
  'نيسان',
  'أيار',
  'حزيران',
  'تموز',
  'آب',
  'أيلول',
  'تشرين الأول',
  'تشرين الثاني',
  'كانون الأول',
];
const _monthsEn = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// «2026-08» ← «آب 2026».
String monthOf(BuildContext context, String ym) {
  final parts = ym.split('-');
  final m = parts.length > 1 ? int.tryParse(parts[1]) : null;
  if (m == null || m < 1 || m > 12) return ym;
  final names = Strings.of(context).isArabic ? _monthsAr : _monthsEn;
  return '${names[m - 1]} ${parts[0]}';
}

Tone feeTone(String status) => switch (status) {
  'paid' => Tone.success,
  'partial' => Tone.warm,
  'draft' => Tone.muted,
  'cancelled' => Tone.muted,
  _ => Tone.danger,
};

String feeStatusLabel(BuildContext context, Map<String, dynamic> f) {
  if (Strings.of(context).isArabic && f.str('status_label').isNotEmpty) {
    return f.str('status_label');
  }
  return switch (f.str('status')) {
    'paid' => 'Paid',
    'partial' => 'Partly paid',
    'late' => 'Overdue',
    'draft' => 'Draft',
    'unpaid' => 'Unpaid',
    'cancelled' => 'Cancelled',
    final s => s,
  };
}

/// المالية للإدارة والسكرتاريا: الفواتير كلها بحالاتها، والتحصيل، وإصدار
/// الفواتير وتسجيل الدفعات.
class StaffFeesScreen extends StatefulWidget {
  const StaffFeesScreen({super.key});

  @override
  State<StaffFeesScreen> createState() => _StaffFeesScreenState();
}

class _StaffFeesScreenState extends State<StaffFeesScreen> {
  String? _status;
  String? _program;
  PickedStudent? _student;
  final List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic> _page = const {};
  int _pageNo = 1;
  bool _loading = true;
  bool _more = false;
  Object? _error;
  late final Future<Map<String, dynamic>>? _report =
      context.read<AppState>().role == Role.admin
      ? context.read<Api>().collectionReport()
      : null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool next = false}) async {
    final api = context.read<Api>();
    setState(() {
      if (next) {
        _more = true;
      } else {
        _loading = true;
        _error = null;
        _pageNo = 1;
      }
    });
    try {
      final page = await api.officeFees(
        status: _status,
        program: _program,
        student: _student?.id,
        page: next ? _pageNo + 1 : 1,
      );
      if (!mounted) return;
      setState(() {
        if (!next) _rows.clear();
        if (next) _pageNo++;
        _rows.addAll(page.objs('items'));
        _page = page;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _more = false;
        });
      }
    }
  }

  Future<void> _newInvoice() async {
    final done = await pushPage<bool>(
      context,
      InvoiceFormScreen(student: _student),
    );
    if (done == true && mounted) _load();
  }

  Future<void> _open(Map<String, dynamic> f) async {
    final changed = await pushPage<bool>(
      context,
      InvoiceScreen(invoice: f.str('id')),
    );
    if (changed == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final summary = _page.obj('summary');
    final options = _page.obj('filter_options');
    final total = _page.integer('total');
    return RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          PrimaryButton(
            label: L('فاتورة جديدة', 'New invoice').of(context),
            icon: Icons.receipt_long_rounded,
            onPressed: _newInvoice,
          ),
          const SizedBox(height: 10),
          StatRow(
            tiles: [
              StatTile(
                value: money(summary.dbl('total')),
                label: L('إجمالي الرسوم', 'Billed').of(context),
              ),
              StatTile(
                value: money(summary.dbl('collected')),
                label: L('المُحصّل', 'Collected').of(context),
                tone: Tone.success,
              ),
            ],
          ),
          const SizedBox(height: 8),
          StatRow(
            tiles: [
              StatTile(
                value: money(summary.dbl('outstanding')),
                label: L('المتبقي', 'Outstanding').of(context),
                tone: Tone.danger,
              ),
              StatTile(
                value: '${fmtNum(summary.dbl('collection_rate'))}%',
                label: L('نسبة التحصيل', 'Collection rate').of(context),
                tone: Tone.info,
              ),
            ],
          ),
          if (_report != null) _collection(),
          const SizedBox(height: 12),
          _chips(
            [
              (null, L('كل الحالات', 'All').of(context)),
              for (final st in options.objs('statuses'))
                (
                  st.str('value'),
                  feeStatusLabel(context, {
                    'status': st.str('value'),
                    'status_label': st.str('label'),
                  }),
                ),
            ],
            _status,
            (v) => _status = v,
          ),
          if (options.strs('programs').isNotEmpty) ...[
            const SizedBox(height: 6),
            _chips(
              [
                (null, L('كل الصفوف', 'All grades').of(context)),
                for (final p in sortGrades(options.strs('programs'))) (p, p),
              ],
              _program,
              (v) => _program = v,
            ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _student == null
                ? ActionChip(
                    avatar: const Icon(Icons.person_search_rounded, size: 18),
                    label: Text(L('طالب محدد', 'One pupil').of(context)),
                    onPressed: () async {
                      final p = await pickStudent(context);
                      if (p == null || !mounted) return;
                      _student = p;
                      _load();
                    },
                  )
                : InputChip(
                    label: Text(_student!.name),
                    onDeleted: () {
                      _student = null;
                      _load();
                    },
                  ),
          ),
          if (_student != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => pushPage<void>(
                  context,
                  TeacherPage(
                    title: L(
                      'كشف حساب ${_student!.name}',
                      '${_student!.name} — statement',
                    ).of(context),
                    body: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: StatementScreen(student: _student!.id),
                    ),
                  ),
                ),
                icon: const Icon(Icons.account_balance_wallet_rounded),
                label: Text(L('كشف الحساب', 'Statement').of(context)),
              ),
            ),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            ErrorView(
              error: _error,
              title: L(
                'تعذّر تحميل الفواتير',
                'Could not load invoices',
              ).of(context),
              onRetry: _load,
            )
          else if (_rows.isEmpty)
            EmptyState(
              icon: Icons.receipt_long_rounded,
              title: L('لا توجد فواتير', 'No invoices').of(context),
            )
          else ...[
            Text(
              L('$total فاتورة', '$total invoices').of(context),
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
            const SizedBox(height: 6),
            for (final f in _rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _InvoiceRow(fee: f, onTap: () => _open(f)),
              ),
            if (_rows.length < total)
              Center(
                child: _more
                    ? const CircularProgressIndicator()
                    : TextButton(
                        onPressed: () => _load(next: true),
                        child: Text(L('المزيد', 'Load more').of(context)),
                      ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _chips(
    List<(String?, String)> options,
    String? value,
    ValueChanged<String?> pick,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (code, label) in options)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: ChoiceChip(
              label: Text(label),
              selected: value == code,
              onSelected: (_) {
                pick(code);
                _load();
              },
            ),
          ),
      ],
    ),
  );

  Widget _collection() => FutureBuilder<Map<String, dynamic>>(
    future: _report,
    builder: (context, snap) {
      final c = context.c;
      final months = snap.data?.objs('months') ?? const [];
      final late = (snap.data?.objs('by_status') ?? const [])
          .where((s) => s.str('status') == 'late')
          .fold<int>(0, (n, s) => n + s.integer('count'));
      if (months.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      L('التحصيل الشهري', 'Collection by month').of(context),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                  ),
                  if (late > 0)
                    Pill(
                      L('$late متأخرة', '$late overdue').of(context),
                      tone: Tone.danger,
                    ),
                ],
              ),
              for (final m in months) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        monthOf(context, m.str('month')),
                        style: TextStyle(fontSize: 12, color: c.fg),
                      ),
                    ),
                    Num(
                      '${money(m.dbl('collected'))} / ${money(m.dbl('billed'))}',
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Meter(
                  value: m.dbl('billed') == 0
                      ? 0
                      : (m.dbl('collected') / m.dbl('billed'))
                            .clamp(0, 1)
                            .toDouble(),
                  color: c.success,
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({required this.fee, required this.onTap});

  final Map<String, dynamic> fee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final f = fee;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  f.str('student_name', f.str('student')),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    f.str('grade'),
                    L(
                      'استحقاق ${f.str('due_date')}',
                      'due ${f.str('due_date')}',
                    ).of(context),
                  ].where((x) => x.isNotEmpty).join(' · ').bidi,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
                const SizedBox(height: 6),
                Num(
                  '${money(f.dbl('paid'))} / ${money(f.dbl('total'))}',
                  style: TextStyle(fontSize: 12, color: c.fg),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Pill(feeStatusLabel(context, f), tone: feeTone(f.str('status'))),
              if (f.dbl('outstanding') > 0) ...[
                const SizedBox(height: 6),
                Num(
                  money(f.dbl('outstanding')),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: c.danger,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// فاتورة واحدة: بنودها ودفعاتها، وتسجيل دفعة أو اعتماد المسودة أو إلغاؤها.
/// يعيد `true` إن تغيّر شيء.
class InvoiceScreen extends StatefulWidget {
  const InvoiceScreen({super.key, required this.invoice});

  final String invoice;

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  late Future<(Map<String, dynamic>, List<Map<String, dynamic>>)> _future =
      _load();
  bool _changed = false;

  Future<(Map<String, dynamic>, List<Map<String, dynamic>>)> _load() async {
    final api = context.read<Api>();
    final detail = api.feeDetail(widget.invoice);
    final payments = api.feePayments(widget.invoice);
    return (await detail, await payments);
  }

  void _reload() => setState(() {
    _changed = true;
    _future = _load();
  });

  Future<void> _pay(Map<String, dynamic> f) async {
    final done = await showAppSheet<bool>(
      context,
      child: _PaymentSheet(fee: f),
    );
    if (done == true && mounted) _reload();
  }

  Future<void> _post(Map<String, dynamic> f) async {
    final ok = await confirmAction(
      context,
      title: L('اعتماد الفاتورة؟', 'Post this invoice?').of(context),
      body: L(
        'سيُسجَّل القيد المحاسبي بمبلغ ${money(f.dbl('total'))}. بعد الاعتماد لا يمكن التعديل — يلزم الإلغاء.',
        'This posts ${money(f.dbl('total'))} to the ledger. After that it can only be cancelled.',
      ).of(context),
      confirm: L('اعتماد', 'Post').of(context),
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.submitInvoice(widget.invoice),
      success: L('تم اعتماد الفاتورة', 'Invoice posted').of(context),
    );
    if (res != null && mounted) _reload();
  }

  Future<void> _cancel(Map<String, dynamic> f) async {
    final draft = f.integer('docstatus') == 0;
    final ok = await confirmAction(
      context,
      title: draft
          ? L('حذف المسودة؟', 'Delete this draft?').of(context)
          : L('إلغاء الفاتورة؟', 'Cancel this invoice?').of(context),
      body: draft
          ? null
          : L(
              'تُكتب قيود عكسية ولا يُحذف شيء — السجل المحاسبي يبقى سليماً.',
              'Reversing entries are written; nothing is deleted.',
            ).of(context),
      confirm: draft
          ? L('حذف', 'Delete').of(context)
          : L('إلغاء الفاتورة', 'Cancel invoice').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.cancelInvoice(widget.invoice),
      success: draft
          ? L('حُذفت المسودة', 'Draft deleted').of(context)
          : L('أُلغيت الفاتورة', 'Invoice cancelled').of(context),
    );
    if (res == null || !mounted) return;
    if (draft) {
      Navigator.of(context).pop(true);
    } else {
      _reload();
    }
  }

  Future<void> _edit(Map<String, dynamic> f) async {
    final done = await pushPage<bool>(
      context,
      InvoiceFormScreen(
        student: (
          id: f.str('student'),
          name: f.str('student_name'),
          grade: f.str('grade'),
        ),
        draft: f,
      ),
    );
    if (done == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: TeacherPage(
        title: widget.invoice,
        body: FutureBuilder<(Map<String, dynamic>, List<Map<String, dynamic>>)>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting &&
                !snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ErrorView(
                error: snap.error,
                title: L('تعذّر تحميل الفاتورة', 'Could not load').of(context),
                onRetry: () => setState(() {
                  _future = _load();
                }),
              );
            }
            final (f, payments) = snap.data!;
            final draft = f.integer('docstatus') == 0;
            final cancelled = f.integer('docstatus') == 2;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              f.str('student_name'),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: c.fg,
                              ),
                            ),
                          ),
                          Pill(
                            cancelled
                                ? L('ملغاة', 'Cancelled').of(context)
                                : feeStatusLabel(context, f),
                            tone: cancelled
                                ? Tone.muted
                                : feeTone(f.str('status')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          f.str('grade'),
                          f.str('term'),
                        ].where((x) => x.isNotEmpty).join(' · ').bidi,
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                      Text(
                        L(
                          'إصدار ${ltr(f.str('date'))} · استحقاق ${ltr(f.str('due_date'))}',
                          'Issued ${f.str('date')} · due ${f.str('due_date')}',
                        ).of(context),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                      const SizedBox(height: 12),
                      StatRow(
                        tiles: [
                          StatTile(
                            value: money(f.dbl('total')),
                            label: L('الإجمالي', 'Total').of(context),
                          ),
                          StatTile(
                            value: money(f.dbl('paid')),
                            label: L('المدفوع', 'Paid').of(context),
                            tone: Tone.success,
                          ),
                          StatTile(
                            value: money(f.dbl('outstanding')),
                            label: L('المتبقي', 'Due').of(context),
                            tone: Tone.danger,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SectionLabel(L('البنود', 'Lines').of(context)),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final (i, l) in f.objs('components').indexed) ...[
                        if (i > 0) Divider(height: 1, color: c.border),
                        ListTile(
                          dense: true,
                          title: Text(
                            l.str('description', l.str('category')),
                            style: TextStyle(fontSize: 13, color: c.fg),
                          ),
                          subtitle: l.str('category') != l.str('description')
                              ? Text(l.str('category'))
                              : null,
                          trailing: Num(
                            money(l.dbl('amount')),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                SectionLabel(L('الدفعات', 'Payments').of(context)),
                if (payments.isEmpty)
                  Text(
                    L('لا دفعات بعد', 'No payments yet').of(context),
                    style: TextStyle(color: c.muted),
                  )
                else
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final (i, p) in payments.indexed) ...[
                          if (i > 0) Divider(height: 1, color: c.border),
                          ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.payments_rounded,
                              color: c.success,
                            ),
                            title: Num(
                              money(p.dbl('amount')),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                            subtitle: Text(
                              [
                                p.str('date'),
                                p.str('mode'),
                                p.str('id'),
                              ].where((x) => x.isNotEmpty).join(' · ').bidi,
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                if (!cancelled && !draft && f.dbl('outstanding') > 0)
                  PrimaryButton(
                    label: L('تسجيل دفعة', 'Record a payment').of(context),
                    icon: Icons.add_card_rounded,
                    onPressed: () => _pay(f),
                  ),
                if (draft) ...[
                  PrimaryButton(
                    label: L('اعتماد الفاتورة', 'Post invoice').of(context),
                    icon: Icons.verified_rounded,
                    onPressed: () => _post(f),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _edit(f),
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: Text(L('تعديل المسودة', 'Edit draft').of(context)),
                  ),
                ],
                if (!cancelled && f.dbl('paid') < 0.005)
                  TextButton(
                    onPressed: () => _cancel(f),
                    child: Text(
                      draft
                          ? L('حذف المسودة', 'Delete draft').of(context)
                          : L('إلغاء الفاتورة', 'Cancel invoice').of(context),
                      style: TextStyle(color: c.danger),
                    ),
                  ),
                if (!cancelled && f.dbl('paid') >= 0.005 && !draft)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      L(
                        'عليها دفعات — ألغِ الدفعات أولاً لإلغاء الفاتورة.',
                        'It has payments; cancel those before the invoice.',
                      ).of(context),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.fee});

  final Map<String, dynamic> fee;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  late final _amount = TextEditingController(
    text: fmtNum(widget.fee.dbl('outstanding')),
  );
  final _reference = TextEditingController();
  late final Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .feeFormOptions();
  String? _mode;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = double.tryParse(_amount.text.trim()) ?? 0;
    final outstanding = widget.fee.dbl('outstanding');
    if (value <= 0) {
      showAppToast(
        context,
        L('أدخل مبلغاً صحيحاً', 'Enter a valid amount').of(context),
      );
      return;
    }
    if (value > outstanding + 0.005) {
      showAppToast(
        context,
        L(
          'المبلغ أكبر من المتبقي (${money(outstanding)})',
          'More than what is due (${money(outstanding)})',
        ).of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.recordPayment(
        invoice: widget.fee.str('id'),
        amount: value,
        mode: _mode,
        reference: _reference.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res == null) return;
    showAppToast(
      context,
      res.dbl('outstanding') > 0
          ? L(
              'تم تسجيل الدفعة — المتبقي ${money(res.dbl('outstanding'))}',
              'Payment recorded — ${money(res.dbl('outstanding'))} still due',
            ).of(context)
          : L('سُدّدت الفاتورة بالكامل', 'Invoice paid in full').of(context),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: L('تسجيل دفعة', 'Record a payment').of(context)),
        FieldLabel(L('المبلغ', 'Amount').of(context), required: true),
        AppTextField(controller: _amount, number: true),
        const SizedBox(height: 10),
        FieldLabel(L('طريقة الدفع', 'Method').of(context)),
        FutureBuilder<Map<String, dynamic>>(
          future: _options,
          builder: (context, snap) => Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in snap.data?.strs('modes') ?? const <String>[])
                ChoiceChip(
                  label: Text(m),
                  selected: _mode == m,
                  onSelected: (_) =>
                      setState(() => _mode = _mode == m ? null : m),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        FieldLabel(
          L('رقم المرجع (اختياري)', 'Reference (optional)').of(context),
        ),
        AppTextField(
          controller: _reference,
          hint: L('رقم الشيك أو الإيصال', 'Cheque or receipt no.').of(context),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: L('تسجيل الدفعة', 'Record payment').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// بند في فاتورة قيد الإنشاء.
class _Line {
  _Line({this.item = '', String description = '', double amount = 0})
    : description = TextEditingController(text: description),
      amount = TextEditingController(text: amount == 0 ? '' : fmtNum(amount));

  String item;
  final TextEditingController description;
  final TextEditingController amount;

  double get value => double.tryParse(amount.text.trim()) ?? 0;

  void dispose() {
    description.dispose();
    amount.dispose();
  }
}

/// إصدار فاتورة لطالب: التسجيل الدراسي، وهيكل الرسوم نقطة بداية تُعدَّل
/// بنوده، ثم الحفظ مسودة أو الاعتماد. يعيد `true` بعد الحفظ.
class InvoiceFormScreen extends StatefulWidget {
  const InvoiceFormScreen({super.key, this.student, this.draft});

  final PickedStudent? student;

  /// مسودة قائمة تُعدَّل (من `fees.fee_detail`).
  final Map<String, dynamic>? draft;

  @override
  State<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends State<InvoiceFormScreen> {
  late PickedStudent? _student = widget.student;
  late final Future<Map<String, dynamic>> _formOptions = context
      .read<Api>()
      .feeFormOptions();
  Future<(List<Map<String, dynamic>>, Map<String, dynamic>)>? _studentData;
  String? _enrollment;
  String? _structure;
  final List<_Line> _lines = [];
  late String _posting = isoDate(DateTime.now());
  late String _due = isoDate(DateTime.now().add(const Duration(days: 30)));
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    if (d != null) {
      _enrollment = d.strOr('enrollment');
      _posting = d.str('date', _posting);
      _due = d.str('due_date', _due);
      for (final l in d.objs('components')) {
        _lines.add(
          _Line(
            item: l.str('category'),
            description: l.str('description'),
            amount: l.dbl('amount'),
          ),
        );
      }
    }
    if (_student != null) _loadStudent();
  }

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  void _loadStudent() {
    final api = context.read<Api>();
    final id = _student!.id;
    _studentData = () async {
      final e = api.studentEnrollments(id);
      final o = api.structureOptions(id);
      final enrollments = await e;
      final options = await o;
      if (mounted) {
        setState(() {
          if (_enrollment == null && enrollments.length == 1) {
            _enrollment = enrollments.single.str('id');
          }
          if (widget.draft == null && _structure == null) {
            final suggested = options
                .objs('structures')
                .where((s) => s.flag('suggested'));
            if (suggested.isNotEmpty) _pickStructure(suggested.first.str('id'));
          }
        });
      }
      return (enrollments, options);
    }();
  }

  Future<void> _pickStructure(String? id) async {
    setState(() => _structure = id);
    if (id == null) return;
    final preview = await context.read<Api>().structurePreview(id);
    if (!mounted || _structure != id) return;
    setState(() {
      for (final l in _lines) {
        l.dispose();
      }
      _lines
        ..clear()
        ..addAll([
          for (final c in preview.objs('components'))
            _Line(
              item: c.str('item', c.str('category')),
              description: c.str('description', c.str('category')),
              amount: c.dbl('amount'),
            ),
        ]);
    });
  }

  String? _problem() {
    if (_student == null) return L('اختر الطالب', 'Choose a pupil').of(context);
    if (_enrollment == null) {
      return L('اختر التسجيل الدراسي', 'Choose the enrolment').of(context);
    }
    if (_lines.isEmpty) {
      return L(
        'أضف بنداً واحداً على الأقل',
        'Add at least one line',
      ).of(context);
    }
    if (_lines.any((l) => l.item.isEmpty)) {
      return L('كل بند يحتاج صنفاً', 'Every line needs a category').of(context);
    }
    if (_lines.any((l) => l.value <= 0)) {
      return L(
        'كل بند يحتاج مبلغاً أكبر من صفر',
        'Every line needs an amount above zero',
      ).of(context);
    }
    return null;
  }

  Future<void> _save({required bool post}) async {
    final problem = _problem();
    if (problem != null) {
      showAppToast(context, problem);
      return;
    }
    final total = _lines.fold<double>(0, (a, l) => a + l.value);
    if (post) {
      final ok = await confirmAction(
        context,
        title: L('اعتماد الفاتورة؟', 'Post this invoice?').of(context),
        body: L(
          'سيُسجَّل القيد المحاسبي بمبلغ ${money(total)}. بعد الاعتماد لا يمكن التعديل.',
          'This posts ${money(total)} to the ledger; it cannot be edited after.',
        ).of(context),
        confirm: L('اعتماد', 'Post').of(context),
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.invoiceStudent({
        'student': _student!.id,
        'program_enrollment': _enrollment,
        if (widget.draft != null) 'invoice': widget.draft!.str('id'),
        'components': [
          for (final l in _lines)
            {
              'item': l.item,
              'category': l.item,
              'amount': l.value,
              'description': l.description.text.trim(),
            },
        ],
        'posting_date': _posting,
        'due_date': _due,
        'submit': post ? 1 : 0,
      }),
      success: post
          ? L('تم إصدار الفاتورة واعتمادها', 'Invoice posted').of(context)
          : L('حُفظت المسودة', 'Draft saved').of(context),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  Future<String?> _date(String current) async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(current) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 3),
    );
    return d == null ? null : isoDate(d);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final total = _lines.fold<double>(0, (a, l) => a + l.value);
    return TeacherPage(
      title: widget.draft == null
          ? L('فاتورة رسوم', 'Fee invoice').of(context)
          : L('تعديل المسودة', 'Edit draft').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => _save(post: false),
                child: Text(L('حفظ كمسودة', 'Save draft').of(context)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: PrimaryButton(
                label: L('حفظ واعتماد', 'Save and post').of(context),
                loading: _busy,
                onPressed: _busy ? null : () => _save(post: true),
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          FieldLabel(L('الطالب', 'Pupil').of(context), required: true),
          PickerBox(
            icon: Icons.person_rounded,
            text: _student == null
                ? L('اختر الطالب', 'Choose a pupil').of(context)
                : '${_student!.name}${_student!.grade.isEmpty ? '' : ' · ${_student!.grade}'}',
            placeholder: _student == null,
            onTap: widget.draft != null
                ? null
                : () async {
                    final p = await pickStudent(context);
                    if (p == null || !mounted) return;
                    setState(() {
                      _student = p;
                      _enrollment = null;
                      _structure = null;
                      for (final l in _lines) {
                        l.dispose();
                      }
                      _lines.clear();
                      _loadStudent();
                    });
                  },
          ),
          if (_studentData != null)
            FutureBuilder<(List<Map<String, dynamic>>, Map<String, dynamic>)>(
              future: _studentData,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final (enrollments, options) = snap.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    FieldLabel(
                      L('التسجيل الدراسي', 'Enrolment').of(context),
                      required: true,
                    ),
                    if (enrollments.isEmpty)
                      Text(
                        L(
                          'هذا الطالب غير مسجّل في أي برنامج — سجّله أولاً قبل الفوترة.',
                          'This pupil has no enrolment — enrol them before billing.',
                        ).of(context),
                        style: TextStyle(fontSize: 12, color: c.danger),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final e in enrollments)
                            ChoiceChip(
                              label: Text(
                                '${e.str('program', e.str('id'))} — ${e.str('academicYear')}'
                                    .bidi,
                              ),
                              selected: _enrollment == e.str('id'),
                              onSelected: (_) =>
                                  setState(() => _enrollment = e.str('id')),
                            ),
                        ],
                      ),
                    if (widget.draft == null) ...[
                      const SizedBox(height: 12),
                      FieldLabel(
                        L(
                          'هيكل الرسوم (نقطة بداية تُعدَّل بنودها)',
                          'Fee structure (a starting point)',
                        ).of(context),
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ChoiceChip(
                            label: Text(
                              L('بنود يدوية', 'Manual lines').of(context),
                            ),
                            selected: _structure == null,
                            onSelected: (_) => _pickStructure(null),
                          ),
                          for (final st in options.objs('structures'))
                            ChoiceChip(
                              label: Text(
                                '${st.str('program', st.str('id'))} · ${money(st.dbl('total'))}${st.flag('suggested') ? ' ★' : ''}',
                              ),
                              selected: _structure == st.str('id'),
                              onSelected: (_) => _pickStructure(st.str('id')),
                            ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  L('بنود الفاتورة', 'Lines').of(context),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _lines.add(_Line())),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(L('بند جديد', 'Add line').of(context)),
              ),
            ],
          ),
          FutureBuilder<Map<String, dynamic>>(
            future: _formOptions,
            builder: (context, snap) {
              final categories = snap.data?.strs('categories') ?? const [];
              return Column(
                children: [
                  for (final (i, l) in _lines.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButton<String>(
                                    isExpanded: true,
                                    value: l.item.isEmpty ? null : l.item,
                                    hint: Text(
                                      L('الصنف', 'Category').of(context),
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium!
                                        .copyWith(fontSize: 13, color: c.fg),
                                    items: [
                                      for (final cat in {
                                        ...categories,
                                        if (l.item.isNotEmpty) l.item,
                                      })
                                        DropdownMenuItem(
                                          value: cat,
                                          child: Text(cat),
                                        ),
                                    ],
                                    onChanged: (v) => setState(() {
                                      l.item = v ?? '';
                                      if (l.description.text.isEmpty) {
                                        l.description.text = l.item;
                                      }
                                    }),
                                  ),
                                ),
                                IconButton(
                                  tooltip: L('حذف البند', 'Remove').of(context),
                                  onPressed: () => setState(
                                    () => _lines.removeAt(i).dispose(),
                                  ),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: c.danger,
                                  ),
                                ),
                              ],
                            ),
                            AppTextField(
                              controller: l.description,
                              hint: L('الوصف', 'Description').of(context),
                              dense: true,
                            ),
                            const SizedBox(height: 6),
                            AppTextField(
                              controller: l.amount,
                              hint: L('المبلغ', 'Amount').of(context),
                              number: true,
                              dense: true,
                              onChanged: (_) => setState(() {}),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_lines.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        L(
                          'اختر هيكل رسوم أو أضف بنداً يدوياً.',
                          'Pick a structure or add a line by hand.',
                        ).of(context),
                        style: TextStyle(color: c.muted),
                      ),
                    ),
                ],
              );
            },
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  L('الإجمالي', 'Total').of(context),
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.fg),
                ),
              ),
              Num(
                money(total),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: c.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FieldLabel(L('تاريخ الفاتورة', 'Invoice date').of(context)),
                    PickerBox(
                      icon: Icons.event_rounded,
                      text: _posting,
                      onTap: () async {
                        final d = await _date(_posting);
                        if (d != null) setState(() => _posting = d);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FieldLabel(L('الاستحقاق', 'Due').of(context)),
                    PickerBox(
                      icon: Icons.event_available_rounded,
                      text: _due,
                      onTap: () async {
                        final d = await _date(_due);
                        if (d != null) setState(() => _due = d);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            L(
              'تُحفظ مسودة أولاً — لا يُسجَّل قيد قبل الاعتماد. بعد الاعتماد يلزم الإلغاء للتعديل.',
              'Saved as a draft first; nothing hits the ledger until posted.',
            ).of(context),
            style: TextStyle(fontSize: 11.5, color: c.muted),
          ),
        ],
      ),
    );
  }
}
