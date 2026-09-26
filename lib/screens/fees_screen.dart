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

/// Fees: a gradient hero carrying the outstanding balance and a pay action,
/// then the invoices — the prototype's `isFees` branch.
class FeesScreen extends StatefulWidget {
  const FeesScreen({super.key});

  @override
  State<FeesScreen> createState() => _FeesScreenState();
}

class _FeesScreenState extends State<FeesScreen> {
  late Future<Map<String, dynamic>> _future;
  String? _loadedFor;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final student = context.watch<AppState>().viewedStudent;
    if (_loadedFor != student) {
      _loadedFor = student;
      _future = _load();
    }
  }

  Future<Map<String, dynamic>> _load() {
    final app = context.read<AppState>();
    return context.read<Api>().listFees(student: app.viewedStudent);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: const [
              Skeleton(height: 190, radius: 22),
              SizedBox(height: 13),
              Skeleton(height: 68, radius: 17),
              SizedBox(height: 13),
              Skeleton(height: 68, radius: 17),
            ],
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ErrorView(
            error: error,
            title: s.cannotLoadFees,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }

        final data = snapshot.data ?? const <String, dynamic>{};
        final summary = data['summary'] as Map<String, dynamic>? ?? const {};
        final invoices =
            (data['items'] as List?)
                ?.map((e) => FeeRow.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const <FeeRow>[];

        final outstanding =
            (summary['outstanding'] as num?)?.toDouble() ??
            invoices.fold<double>(0, (sum, row) => sum + row.outstanding);
        final total =
            (summary['total'] as num?)?.toDouble() ??
            invoices.fold<double>(0, (sum, row) => sum + row.total);

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          children: [
            _BalanceCard(
              outstanding: outstanding,
              total: total,
              onPay: () => showAppSheet<void>(
                context,
                child: _PaySheet(outstanding: outstanding),
              ),
            ),
            const SizedBox(height: 13),
            if (invoices.isEmpty)
              EmptyState(icon: Icons.receipt_long_rounded, title: s.noInvoices)
            else
              for (final invoice in invoices) ...[
                _InvoiceRow(invoice: invoice),
                const SizedBox(height: 13),
              ],
          ],
        );
      },
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.outstanding,
    required this.total,
    required this.onPay,
  });

  final double outstanding;
  final double total;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(19),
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
          Text(
            s.totalOutstanding,
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 8),
          Num(
            money(outstanding),
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          if (total > 0) ...[
            const SizedBox(height: 6),
            Text(
              s.outOf(money(total)),
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
          if (outstanding > 0) ...[
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onPay,
                style: FilledButton.styleFrom(
                  backgroundColor: c.warm,
                  foregroundColor: const Color(0xFF3A2708),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.credit_card_rounded, size: 19),
                    const SizedBox(width: 8),
                    Text(
                      s.payNow,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({required this.invoice});

  final FeeRow invoice;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final tone = switch (invoice.status) {
      'paid' => Tone.success,
      'partial' => Tone.warm,
      'late' => Tone.danger,
      _ => Tone.muted,
    };
    final label =
        invoice.statusLabel ??
        switch (invoice.status) {
          'paid' => s.paid,
          'partial' => s.partial,
          'late' => s.late,
          _ => s.draft,
        };
    final (bg, fg) = c.tone(tone);

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.receipt_long_rounded, size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  invoice.term?.isNotEmpty == true
                      ? invoice.term!
                      : (invoice.studentName ?? s.feeInvoice),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 3),
                Num(
                  [
                    if (invoice.dueDate.isNotEmpty)
                      s.dueDateLabel(invoice.dueDate),
                    money(
                      invoice.outstanding > 0
                          ? invoice.outstanding
                          : invoice.total,
                    ),
                  ].join(' · ').bidi,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Pill(label, tone: tone),
        ],
      ),
    );
  }
}

/// The payment sheet. The backend has no online-payment endpoint yet — only
/// `fees.record_payment`, which is a cashier action, not a card charge — so
/// the sheet shows the amount and the methods from the design and stops short
/// of pretending a payment went through.
class _PaySheet extends StatefulWidget {
  const _PaySheet({required this.outstanding});

  final double outstanding;

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  int _method = 0;

  static List<(String, IconData)> _methodsFor(Strings s) => [
    (s.creditCard, Icons.credit_card_rounded),
    (s.mobileWallet, Icons.account_balance_wallet_rounded),
    (s.bankTransfer, Icons.account_balance_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(title: s.payFees),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: c.secondary,
            borderRadius: BorderRadius.circular(17),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.amountDue, style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 6),
              Num(
                money(widget.outstanding),
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        for (var i = 0; i < _methodsFor(s).length; i++) ...[
          if (i > 0) const SizedBox(height: 9),
          GestureDetector(
            onTap: () => setState(() => _method = i),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: i == _method ? c.primarySoft : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: i == _method ? c.primary : c.border),
              ),
              child: Row(
                children: [
                  Icon(
                    _methodsFor(s)[i].$2,
                    size: 21,
                    color: i == _method ? c.primary : c.fg,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      _methodsFor(s)[i].$1,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: i == _method ? c.primary : c.fg,
                      ),
                    ),
                  ),
                  Icon(
                    i == _method
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: i == _method ? c.primary : c.muted,
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        PrimaryButton(
          label: s.continuePayment,
          color: c.success,
          onPressed: () {
            Navigator.of(context).pop();
            // Honest about the gap: no payment gateway is wired up yet.
            showAppToast(context, s.onlinePaymentSoon);
          },
        ),
      ],
    );
  }
}
