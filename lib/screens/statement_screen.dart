import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';

/// كشف حساب الابن المختار.
///
/// من دفتر الأستاذ لحساب زبون الطالب: كل ما على الحساب — رسوم المدرسة
/// ومشتريات المتجر والمرتجعات والدفعات والقيود — مع رصيد جارٍ هو رصيد
/// الدفاتر حرفياً. وكل حركة تُفتح على تفاصيلها: الفاتورة بأصنافها وخصوماتها
/// وأقساطها، والدفعة بما خُصّص منها لكل فاتورة.
class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key, this.student});

  /// طالب بعينه (من شاشة المالية للإدارة)؛ وإلا الابن المختار في الترويسة.
  final String? student;

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  late Future<FamilyStatement> _future;
  String? _loadedFor;
  bool _started = false;
  int _tab = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // تغيير الابن من رأس التطبيق يعيد بناء الكشف له.
    final student = widget.student ?? context.watch<AppState>().viewedStudent;
    if (!_started || _loadedFor != student) {
      _started = true;
      _loadedFor = student;
      _future = _load();
    }
  }

  Future<FamilyStatement> _load() => context.read<Api>().familyStatement(
    student: widget.student ?? context.read<AppState>().viewedStudent,
  );

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _future = next;
    });
    await next;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<FamilyStatement>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: const [
              Skeleton(height: 210, radius: 22),
              SizedBox(height: 13),
              Skeleton(height: 44, radius: 14),
              SizedBox(height: 10),
              Skeleton(height: 70, radius: 16),
              SizedBox(height: 10),
              Skeleton(height: 70, radius: 16),
            ],
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.cannotLoadStatement,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }

        final data = snapshot.data!;
        final summary =
            data.summary ??
            data.children.firstWhere(
              (c) => c.student == data.student,
              orElse: () => data.overall,
            );

        final tabs = [
          s.tabTransactions,
          s.tabTerms,
          s.tabInstallments,
          s.tabPayments,
        ];

        final body = switch (_tab) {
          1 => _Terms(data: data),
          2 => _Installments(items: data.installments),
          3 => _Payments(items: data.payments),
          _ => _Transactions(data: data),
        };

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            children: [
              _Hero(
                name: data.studentName ?? summary.studentName,
                summary: summary,
                balance: data.closingBalance,
              ),
              if (data.notice != null) ...[
                const SizedBox(height: 12),
                _Note(text: data.notice!, tone: Tone.info),
              ],
              const SizedBox(height: 14),
              _Tabs(
                labels: tabs,
                selected: _tab,
                onSelect: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 12),
              body,
            ],
          ),
        );
      },
    );
  }
}

// --- الرأس -------------------------------------------------------------------

class _Hero extends StatelessWidget {
  const _Hero({
    required this.name,
    required this.summary,
    required this.balance,
  });

  final String name;
  final ChildFinance summary;
  final double balance;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final white = Colors.white.withValues(alpha: 0.82);
    final inCredit = balance < -0.004;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c.sidebar, c.primary],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.person_rounded, size: 16, color: white),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: white,
                  ),
                ),
              ),
              if (balance.abs() <= 0.004 && summary.billed > 0)
                _GlassPill(s.settled),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            inCredit ? s.creditBalance : s.balanceDue,
            style: TextStyle(fontSize: 12, color: white),
          ),
          const SizedBox(height: 4),
          Num(
            moneyExact(balance.abs()),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          if (summary.advances > 0.004) ...[
            const SizedBox(height: 4),
            Text(
              s.advancesNote(moneyExact(summary.advances)),
              style: TextStyle(fontSize: 11, color: white),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              _HeroStat(label: s.billedLabel, value: summary.billed),
              _HeroStat(label: s.discountsLabel, value: summary.discounts),
              _HeroStat(label: s.returnsLabel, value: summary.returns),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _HeroStat(label: s.paidLabel, value: summary.paid),
              _HeroStat(
                label: s.overdueLabel,
                value: summary.overdue,
                alert: summary.overdue > 0.004,
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            summary.lastPayment == null
                ? s.noPaymentsYet
                : '${s.lastPaymentOn}: ${summary.lastPayment}',
            style: TextStyle(fontSize: 11, color: white),
          ),
        ],
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    ),
  );
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    this.alert = false,
  });

  final String label;
  final double value;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 2),
          Num(
            moneyExact(value),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: alert ? const Color(0xFFFFD7A0) : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.secondary,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? c.card : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: i == selected ? c.primary : c.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.tone, this.title});
  final String text;
  final String? title;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(text, style: TextStyle(fontSize: 12, height: 1.6, color: fg)),
        ],
      ),
    );
  }
}

// --- الحركات ------------------------------------------------------------------

class _Transactions extends StatelessWidget {
  const _Transactions({required this.data});
  final FamilyStatement data;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (data.ledger.isEmpty) {
      return EmptyState(
        icon: Icons.receipt_long_rounded,
        title: s.noTransactions,
      );
    }
    return Column(
      children: [
        // الأحدث أولاً في العرض، والرصيد محسوب بترتيب التاريخ.
        for (final row in data.ledger.reversed) ...[
          _LedgerTile(row: row),
          const SizedBox(height: 9),
        ],
        if (data.elsewhere.isNotEmpty) ...[
          const SizedBox(height: 4),
          _Note(
            tone: Tone.warm,
            title: s.elsewhereTitle,
            text: [
              for (final e in data.elsewhere)
                '${e.invoice} · ${e.date} · ${moneyExact(e.total)}\n'
                    '${s.elsewhereLine(e.customer)}',
            ].join('\n\n'),
          ),
        ],
      ],
    );
  }
}

(Tone, IconData, String) _kindStyle(Strings s, String kind) => switch (kind) {
  'payment' => (Tone.success, Icons.payments_rounded, s.kindPayment),
  'return' => (Tone.info, Icons.assignment_return_rounded, s.kindReturn),
  'credit' => (Tone.info, Icons.receipt_rounded, s.kindCredit),
  'refund' => (Tone.warm, Icons.currency_exchange_rounded, s.kindRefund),
  'opening' => (Tone.muted, Icons.flag_rounded, s.kindOpening),
  'journal' ||
  'adjustment' ||
  'other' => (Tone.muted, Icons.tune_rounded, s.kindJournal),
  _ => (Tone.primary, Icons.request_quote_rounded, s.kindInvoice),
};

/// حركة واحدة، تُفتح على تفاصيلها.
class _LedgerTile extends StatefulWidget {
  const _LedgerTile({required this.row});
  final LedgerRow row;

  @override
  State<_LedgerTile> createState() => _LedgerTileState();
}

class _LedgerTileState extends State<_LedgerTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final row = widget.row;
    final (tone, icon, kind) = _kindStyle(s, row.kind);
    final (bg, fg) = c.tone(tone);
    final isDebit = row.debit > 0;
    final amount = isDebit ? row.debit : row.credit;
    final hasDetail =
        row.invoice != null ||
        row.payment != null ||
        (row.journalRemark?.isNotEmpty ?? false);

    return AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      onTap: hasDetail ? () => setState(() => _open = !_open) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: fg),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Pill(kind, tone: tone),
                        const SizedBox(width: 7),
                        Num(
                          row.date,
                          style: TextStyle(fontSize: 11, color: c.muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      row.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        row.reference,
                        if (row.period.isNotEmpty) row.period,
                      ].join(' · ').bidi,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Num(
                    '${isDebit ? '+' : '−'}${moneyExact(amount)}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: isDebit ? c.danger : c.success,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.runningBalance,
                    style: TextStyle(fontSize: 10, color: c.muted),
                  ),
                  Num(
                    moneyExact(row.balance),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                  if (hasDetail)
                    Icon(
                      _open
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                      color: c.muted,
                    ),
                ],
              ),
            ],
          ),
          if (_open) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: c.border),
            const SizedBox(height: 10),
            if (row.invoice != null) _InvoiceBody(invoice: row.invoice!),
            if (row.payment != null) _PaymentBody(payment: row.payment!),
            if (row.journalRemark?.isNotEmpty ?? false)
              Text(
                row.journalRemark!,
                style: TextStyle(fontSize: 12, color: c.fg),
              ),
          ],
        ],
      ),
    );
  }
}

/// تفاصيل فاتورة: الأصناف، ثم ما بين الإجمالي والصافي، ثم الأقساط.
class _InvoiceBody extends StatelessWidget {
  const _InvoiceBody({required this.invoice});
  final InvoiceDetail invoice;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final i = invoice;
    final head = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w800,
      color: c.muted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(flex: 5, child: Text(s.colItem, style: head)),
            Expanded(
              flex: 2,
              child: Text(s.colQty, style: head, textAlign: TextAlign.center),
            ),
            Expanded(
              flex: 3,
              child: Text(s.colPrice, style: head, textAlign: TextAlign.end),
            ),
            Expanded(
              flex: 3,
              child: Text(s.colAmount, style: head, textAlign: TextAlign.end),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (final l in i.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: l.isDiscount ? c.success : c.fg,
                        ),
                      ),
                      if (l.discount > 0.004)
                        Text(
                          '${s.discountTag} ${l.discountPercent > 0 ? '${_trim(l.discountPercent)}٪ · ' : ''}'
                          '−${moneyExact(l.discount)}',
                          style: TextStyle(fontSize: 10.5, color: c.success),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Num(
                    _trim(l.qty.abs()),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: c.fg),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (l.discount > 0.004)
                        Num(
                          moneyExact(l.listRate),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: c.muted,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      Num(
                        moneyExact(l.rate),
                        style: TextStyle(fontSize: 12, color: c.fg),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Num(
                    moneyExact(l.amount.abs()),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: l.isDiscount ? c.success : c.fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Divider(height: 14, color: c.border),
        if (i.totalDiscount > 0.004) ...[
          _Line(s.grossLabel, i.gross),
          if (i.itemDiscount > 0.004)
            _Line(s.itemDiscountLabel, -i.itemDiscount, color: c.success),
        ],
        if (i.invoiceDiscount > 0.004)
          _Line(
            s.invoiceDiscountLabel(
              i.invoiceDiscountPercent > 0
                  ? ' (${_trim(i.invoiceDiscountPercent)}٪)'
                  : '',
            ),
            -i.invoiceDiscount,
            color: c.success,
          ),
        for (final t in i.taxes) _Line(t.description, t.amount),
        if (i.rounding.abs() > 0.004) _Line(s.roundingLabel, i.rounding),
        _Line(
          i.isReturn ? s.returnTotal : s.invoiceTotal,
          i.total.abs(),
          strong: true,
        ),
        if (i.isReturn && (i.returnAgainst ?? '').isNotEmpty)
          _Line(s.againstInvoice, null, text: i.returnAgainst),
        if (i.paidAtSale > 0.004)
          _Line(s.paidAtSaleLabel, -i.paidAtSale, color: c.success),
        if (!i.isReturn)
          _Line(
            s.remainingOnInvoice,
            i.outstanding,
            strong: true,
            color: i.outstanding > 0.004 ? c.danger : c.success,
          ),
        if (i.dueDate.isNotEmpty && !i.isReturn && i.installments.length <= 1)
          _Line(s.dueOnLabel, null, text: i.dueDate),
        if (i.installments.length > 1) ...[
          const SizedBox(height: 8),
          for (final x in i.installments) _InstallmentRow(item: x),
        ],
        if (i.remarks.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(i.remarks, style: TextStyle(fontSize: 11, color: c.muted)),
        ],
      ],
    );
  }
}

String _trim(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

class _Line extends StatelessWidget {
  const _Line(
    this.label,
    this.value, {
    this.strong = false,
    this.color,
    this.text,
  });

  final String label;
  final double? value;
  final bool strong;
  final Color? color;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final v = value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
                color: c.fg,
              ),
            ),
          ),
          Num(
            text ??
                (v == null
                    ? ''
                    : (v < -0.004 ? '−${moneyExact(v.abs())}' : moneyExact(v))),
            style: TextStyle(
              fontSize: 12,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              color: color ?? c.fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// تفاصيل دفعة: كيف دُفعت، وأين ذهب كل جزء منها.
class _PaymentBody extends StatelessWidget {
  const _PaymentBody({required this.payment});
  final PaymentDetail payment;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final p = payment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (p.mode != null && p.mode!.isNotEmpty)
          _Line(s.paymentMode, null, text: _mode(s, p.mode!)),
        if (p.referenceNo != null && p.referenceNo!.isNotEmpty)
          _Line(
            s.referenceNo,
            null,
            text: [
              p.referenceNo!,
              if (p.referenceDate.isNotEmpty) p.referenceDate,
            ].join(' · ').bidi,
          ),
        if (p.allocations.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            s.allocatedTo,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: c.muted,
            ),
          ),
          const SizedBox(height: 4),
          for (final a in p.allocations)
            _Line(
              [a.invoice, if (a.period.isNotEmpty) a.period].join(' · ').bidi,
              a.amount,
            ),
        ],
        if (p.unallocated > 0.004)
          _Line(s.unallocatedLabel, p.unallocated, color: c.info, strong: true),
      ],
    );
  }
}

String _mode(Strings s, String mode) {
  if (!s.isArabic) return mode;
  return const {
        'Cash': 'نقداً',
        'Cheque': 'شيك',
        'Bank Draft': 'حوالة بنكية',
        'Wire Transfer': 'تحويل بنكي',
        'Credit Card': 'بطاقة ائتمان',
      }[mode] ??
      mode;
}

// --- الفصول -------------------------------------------------------------------

class _Terms extends StatelessWidget {
  const _Terms({required this.data});
  final FamilyStatement data;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    if (data.periods.isEmpty) {
      return EmptyState(icon: Icons.school_rounded, title: s.noTerms);
    }
    return Column(
      children: [
        for (final p in data.periods) ...[
          AppCard(
            radius: 16,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      p.key == 'other'
                          ? Icons.shopping_bag_rounded
                          : Icons.school_rounded,
                      size: 18,
                      color: c.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        p.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                    ),
                    if (p.overdue > 0.004)
                      Pill(s.overdueLabel, tone: Tone.danger)
                    else if (p.outstanding.abs() <= 0.004 && p.billed > 0)
                      Pill(s.settled, tone: Tone.success),
                  ],
                ),
                const SizedBox(height: 10),
                _Line(s.billedLabel, p.billed),
                if (p.discounts > 0.004)
                  _Line(s.discountsLabel, -p.discounts, color: c.success),
                if (p.returns > 0.004)
                  _Line(s.returnsLabel, -p.returns, color: c.info),
                _Line(s.paidLabel, -p.paid, color: c.success),
                if (p.adjustments.abs() > 0.004)
                  _Line(s.adjustmentsLabel, -p.adjustments),
                Divider(height: 12, color: c.border),
                _Line(
                  p.outstanding < -0.004 ? s.termCredit : s.termOutstanding,
                  p.outstanding.abs(),
                  strong: true,
                  color: p.outstanding > 0.004 ? c.danger : c.success,
                ),
                if (p.overdue > 0.004)
                  _Line(s.overdueLabel, p.overdue, color: c.danger),
                const SizedBox(height: 4),
                Text(
                  p.invoices.join(' · ').bidi,
                  style: TextStyle(fontSize: 10.5, color: c.muted),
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

// --- الأقساط ------------------------------------------------------------------

class _Installments extends StatelessWidget {
  const _Installments({required this.items});
  final List<Installment> items;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.event_repeat_rounded,
        title: s.noInstallments,
      );
    }
    return Column(
      children: [
        for (final x in items) ...[
          AppCard(
            radius: 16,
            padding: const EdgeInsets.all(12),
            child: _InstallmentRow(item: x, detailed: true),
          ),
          const SizedBox(height: 9),
        ],
      ],
    );
  }
}

class _InstallmentRow extends StatelessWidget {
  const _InstallmentRow({required this.item, this.detailed = false});
  final Installment item;
  final bool detailed;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final x = item;
    final (tone, label) = switch (x.status) {
      'paid' => (Tone.success, s.installmentPaid),
      'partly' => (Tone.warm, s.installmentPartly),
      'overdue' => (Tone.danger, s.installmentOverdue),
      _ => (Tone.info, s.installmentDue),
    };
    return Padding(
      padding: EdgeInsets.only(bottom: detailed ? 0 : 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  x.of > 1
                      ? s.installmentOf(x.number, x.of)
                      : ((x.description ?? '').isNotEmpty
                            ? x.description!
                            : s.singlePayment),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                Num(
                  '${s.dueOnLabel}: ${x.dueDate}',
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
                if (detailed) ...[
                  if ((x.description ?? '').isNotEmpty && x.of > 1)
                    Text(
                      x.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: c.fg),
                    ),
                  Text(
                    [
                      x.invoice ?? '',
                      x.period ?? '',
                    ].where((e) => e.isNotEmpty).join(' · ').bidi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: c.muted),
                  ),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Pill(label, tone: tone),
              const SizedBox(height: 4),
              Num(
                moneyExact(x.amount),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
              if (x.paid > 0.004 && x.outstanding > 0.004)
                Num(
                  '${s.paidLabel} ${moneyExact(x.paid)}',
                  style: TextStyle(fontSize: 10.5, color: c.success),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// --- الدفعات ------------------------------------------------------------------

class _Payments extends StatelessWidget {
  const _Payments({required this.items});
  final List<PaymentDetail> items;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    if (items.isEmpty) {
      return EmptyState(icon: Icons.payments_rounded, title: s.noPayments);
    }
    return Column(
      children: [
        for (final p in items) ...[
          AppCard(
            radius: 16,
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      p.type == 'Pay'
                          ? Icons.currency_exchange_rounded
                          : Icons.payments_rounded,
                      size: 18,
                      color: p.type == 'Pay' ? c.warm : c.success,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.atSale
                                ? s.paidAtSaleLabel
                                : (p.type == 'Pay'
                                      ? s.kindRefund
                                      : s.kindPayment),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          Num(
                            '${p.date} · ${p.name}',
                            style: TextStyle(fontSize: 10.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    Num(
                      moneyExact(p.amount),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: p.type == 'Pay' ? c.warm : c.success,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _PaymentBody(payment: p),
              ],
            ),
          ),
          const SizedBox(height: 9),
        ],
      ],
    );
  }
}
