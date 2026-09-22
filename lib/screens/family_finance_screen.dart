import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/nav.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// التقرير المالي لكل الأبناء.
///
/// ما يسأله وليّ أمر لأكثر من ابن قبل أي شيء: «كم علينا بالمجموع، ومن منهم
/// متأخّر؟». بطاقة للعائلة كلها، ثم بطاقة لكل ابن تُفتح منها حركاته.
class FamilyFinanceScreen extends StatefulWidget {
  const FamilyFinanceScreen({super.key, required this.onNavigate});

  final ValueChanged<AppScreen?> onNavigate;

  @override
  State<FamilyFinanceScreen> createState() => _FamilyFinanceScreenState();
}

class _FamilyFinanceScreenState extends State<FamilyFinanceScreen> {
  late Future<FamilyStatement> _future = _load();

  // بلا ابن محدّد: الخادم يعيد موقف كل الأبناء.
  Future<FamilyStatement> _load() => context.read<Api>().familyStatement();

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _future = next;
    });
    await next;
  }

  Future<void> _open(ChildFinance child) async {
    await context.read<AppState>().setActiveChild(child.student);
    widget.onNavigate(AppScreen.statement);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return FutureBuilder<FamilyStatement>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: const [
              Skeleton(height: 190, radius: 22),
              SizedBox(height: 13),
              Skeleton(height: 120, radius: 18),
              SizedBox(height: 11),
              Skeleton(height: 120, radius: 18),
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
        if (data.children.isEmpty) {
          return EmptyState(
            icon: Icons.family_restroom_rounded,
            title: s.noChildrenLinked,
          );
        }

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            children: [
              _FamilyHero(total: data.overall, children: data.children.length),
              const SizedBox(height: 18),
              Text(
                s.perChild,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
              const SizedBox(height: 10),
              for (final child in data.children) ...[
                _ChildCard(child: child, onOpen: () => _open(child)),
                const SizedBox(height: 11),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FamilyHero extends StatelessWidget {
  const _FamilyHero({required this.total, required this.children});

  final ChildFinance total;
  final int children;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final white = Colors.white.withValues(alpha: 0.8);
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
              Icon(Icons.family_restroom_rounded, size: 17, color: white),
              const SizedBox(width: 6),
              Text(
                s.familyTotal,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: white,
                ),
              ),
              const Spacer(),
              Num(
                '$children',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(s.balanceDue, style: TextStyle(fontSize: 12, color: white)),
          const SizedBox(height: 4),
          Num(
            moneyExact(total.outstanding),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          if (total.billed > 0.004) ...[
            _Progress(share: total.paidShare, onDark: true),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              _Stat(label: s.billedLabel, value: total.billed, onDark: true),
              _Stat(label: s.paidLabel, value: total.paid, onDark: true),
              _Stat(
                label: s.overdueLabel,
                value: total.overdue,
                onDark: true,
                alert: total.overdue > 0.004,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({required this.child, required this.onOpen});

  final ChildFinance child;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final settled = child.outstanding <= 0.004 && child.billed > 0;
    // لا فواتير على الابن: لا شيء سُدّد ولا شيء مستحق. شريط «سُدّد 100٪»
    // هنا يوحي بأنه دفع ما عليه، وهو لم يُطالَب بشيء أصلاً.
    final nothingBilled = child.billed <= 0.004 && child.outstanding <= 0.004;
    return AppCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: c.primarySoft,
                child: Text(
                  child.studentName.isEmpty
                      ? '؟'
                      : child.studentName.characters.first,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: c.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    Text(
                      s.invoicesCount(child.invoices),
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ],
                ),
              ),
              if (child.overdue > 0.004)
                Pill(s.overdueLabel, tone: Tone.danger)
              else if (settled)
                Pill(s.settled, tone: Tone.success),
            ],
          ),
          const SizedBox(height: 12),
          if (nothingBilled)
            Text(
              s.nothingBilled,
              style: TextStyle(fontSize: 12, color: c.muted),
            )
          else ...[
            _Progress(share: child.paidShare),
            const SizedBox(height: 10),
            Row(
              children: [
                _Stat(label: s.billedLabel, value: child.billed),
                _Stat(label: s.paidLabel, value: child.paid),
                _Stat(
                  label: s.balanceDue,
                  value: child.outstanding,
                  alert: child.outstanding > 0.004,
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  child.lastPayment == null
                      ? s.noPaymentsYet
                      : '${s.lastPaymentOn}: ${child.lastPayment}',
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ),
              Text(
                s.openStatement,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: c.primary,
                ),
              ),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                size: 18,
                color: c.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.share, this.onDark = false});

  final double share;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final percent = (share * 100).round();
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 7,
              backgroundColor: onDark
                  ? Colors.white.withValues(alpha: 0.2)
                  : c.secondary,
              valueColor: AlwaysStoppedAnimation(
                onDark ? Colors.white : c.success,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          s.paidPercent(percent),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: onDark ? Colors.white : c.muted,
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.onDark = false,
    this.alert = false,
  });

  final String label;
  final double value;
  final bool onDark;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: onDark ? Colors.white.withValues(alpha: 0.72) : c.muted,
            ),
          ),
          const SizedBox(height: 2),
          Num(
            money(value),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: alert
                  ? (onDark ? const Color(0xFFFFD7A0) : c.danger)
                  : (onDark ? Colors.white : c.fg),
            ),
          ),
        ],
      ),
    );
  }
}
