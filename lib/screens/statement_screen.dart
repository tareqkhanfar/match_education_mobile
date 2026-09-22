import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// كشف حساب الابن المختار.
///
/// الفواتير والدفعات والإشعارات الدائنة بترتيب تاريخها، مع رصيد جارٍ بعد كل
/// حركة — ما يطلبه وليّ أمر يسأل «كيف وصل المبلغ إلى هذا؟» لا مجرّد قائمة
/// فواتير. الرصيد الأخير هو نفسه المتبقّي في شاشة الرسوم.
class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key});

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  late Future<FamilyStatement> _future;
  String? _loadedFor;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // تغيير الابن من رأس التطبيق يعيد بناء الكشف له.
    final student = context.watch<AppState>().viewedStudent;
    if (!_started || _loadedFor != student) {
      _started = true;
      _loadedFor = student;
      _future = _load();
    }
  }

  Future<FamilyStatement> _load() => context.read<Api>().familyStatement(
    student: context.read<AppState>().viewedStudent,
  );

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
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
              Skeleton(height: 176, radius: 22),
              SizedBox(height: 13),
              Skeleton(height: 64, radius: 16),
              SizedBox(height: 10),
              Skeleton(height: 64, radius: 16),
              SizedBox(height: 10),
              Skeleton(height: 64, radius: 16),
            ],
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.cannotLoadStatement,
            onRetry: () => setState(() => _future = _load()),
          );
        }

        final data = snapshot.data!;
        final student = data.student;
        final summary = data.children.firstWhere(
          (c) => c.student == student,
          orElse: () => data.overall,
        );

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            children: [
              _BalanceHero(
                name: data.studentName ?? summary.studentName,
                balance: data.closingBalance,
                summary: summary,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    s.transactions,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: context.c.fg,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Num(
                    '${data.ledger.length}',
                    style: TextStyle(fontSize: 12, color: context.c.muted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (data.ledger.isEmpty)
                EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: s.noTransactions,
                )
              else
                // الأحدث أولاً في العرض، والرصيد محسوب بترتيب التاريخ.
                for (final row in data.ledger.reversed) ...[
                  _LedgerTile(row: row),
                  const SizedBox(height: 9),
                ],
            ],
          ),
        );
      },
    );
  }
}

class _BalanceHero extends StatelessWidget {
  const _BalanceHero({
    required this.name,
    required this.balance,
    required this.summary,
  });

  final String name;
  final double balance;
  final ChildFinance summary;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final white = Colors.white.withValues(alpha: 0.82);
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
              if (balance <= 0.004 && summary.billed > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    s.settled,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(s.balanceDue, style: TextStyle(fontSize: 12, color: white)),
          const SizedBox(height: 4),
          Num(
            moneyExact(balance),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _HeroStat(label: s.billedLabel, value: summary.billed),
              _HeroStat(label: s.paidLabel, value: summary.paid),
              _HeroStat(
                label: s.overdueLabel,
                value: summary.overdue,
                alert: summary.overdue > 0.004,
              ),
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
            money(value),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: alert ? const Color(0xFFFFD7A0) : Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// حركة واحدة: ما هي، ومتى، وكم أضافت أو خصمت، والرصيد بعدها.
class _LedgerTile extends StatelessWidget {
  const _LedgerTile({required this.row});

  final LedgerRow row;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final (Tone tone, IconData icon, String kind) = switch (row.kind) {
      'payment' => (Tone.success, Icons.payments_rounded, s.kindPayment),
      'credit' => (Tone.info, Icons.receipt_rounded, s.kindCredit),
      'adjustment' => (Tone.muted, Icons.tune_rounded, s.kindAdjustment),
      _ => (Tone.primary, Icons.request_quote_rounded, s.kindInvoice),
    };
    final (bg, fg) = c.tone(tone);
    final isDebit = row.debit > 0;
    final amount = isDebit ? row.debit : row.credit;

    return AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      child: Row(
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
                if (row.period.isNotEmpty ||
                    (isDebit && row.dueDate.isNotEmpty)) ...[
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (row.period.isNotEmpty) row.period,
                      if (isDebit && row.dueDate.isNotEmpty)
                        s.invoiceDueOn(row.dueDate),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                ],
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
            ],
          ),
        ],
      ),
    );
  }
}
