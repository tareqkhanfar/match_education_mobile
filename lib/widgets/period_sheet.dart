import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/period.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import 'kit.dart';
import 'bidi_text.dart';

/// اختيار العام والفصل اللذين يعمل فيهما المستخدم.
///
/// نفس مبدّل الفترة في ترويسة الويب: الاختيار يُحفظ على الخادم للمستخدم،
/// وكل الشاشات تتبعه. فصلٌ مغلق يظهر مع شارة «مغلق» — يُفتح للقراءة فقط.
Future<void> showPeriodSheet(BuildContext context) async {
  final app = context.read<AppState>();
  if (app.period == null) await app.loadPeriod();
  if (!context.mounted) return;
  final period = app.period;
  if (period == null) {
    showAppToast(context, Strings.of(context).cannotReachServer);
    return;
  }
  await showAppSheet<void>(context, child: _PeriodSheet(period: period));
}

class _PeriodSheet extends StatefulWidget {
  const _PeriodSheet({required this.period});

  final PeriodContext period;

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late String? _year =
      widget.period.academicYear ??
      (widget.period.years.isNotEmpty ? widget.period.years.first.name : null);
  late String? _term = widget.period.academicTerm;
  bool _saving = false;

  Future<void> _apply() async {
    if (_saving) return;
    setState(() => _saving = true);
    final app = context.read<AppState>();
    final s = Strings.of(context);
    try {
      await app.setPeriod(academicYear: _year, academicTerm: _term);
      if (!mounted) return;
      Navigator.of(context).pop();
      showAppToast(
        context,
        L('تم تغيير الفترة الدراسية', 'Academic period changed').of(context),
      );
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(context, e.displayIn(s.isArabic));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(context, s.cannotReachServer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final p = widget.period;
    final terms = _year == null ? const <PeriodTerm>[] : p.termsOf(_year!);
    final changed = _year != p.academicYear || _term != p.academicTerm;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: L('الفترة الدراسية', 'Academic period').of(context)),
        const SizedBox(height: 6),
        Text(
          L(
            'كل الشاشات تعرض بيانات الفترة المختارة. الفصل المغلق للقراءة فقط.',
            'Every screen shows the chosen period. A closed term is read-only.',
          ).of(context),
          style: TextStyle(fontSize: 12, color: c.muted, height: 1.6),
        ),
        const SizedBox(height: 14),
        _Label(L('العام الدراسي', 'Academic year').of(context)),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final y in p.years)
              ChoiceChip(
                label: Text(y.closed ? '${y.name} 🔒' : y.name),
                selected: _year == y.name,
                onSelected: (_) => setState(() {
                  _year = y.name;
                  final own = p.termsOf(y.name);
                  // الفصل يتبع العام: فصلٌ من عام آخر لا معنى له هنا.
                  if (!own.any((t) => t.name == _term)) {
                    _term =
                        own.where((t) => !t.closed).firstOrNull?.name ??
                        own.firstOrNull?.name;
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 14),
        _Label(L('الفصل', 'Term').of(context)),
        if (terms.isEmpty)
          Text(
            L('لا فصول لهذا العام', 'No terms in this year').of(context),
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
        for (final t in terms)
          _TermTile(
            term: t,
            selected: _term == t.name,
            onTap: () => setState(() => _term = t.name),
          ),
        const SizedBox(height: 12),
        PrimaryButton(
          label: L('اعتماد الفترة', 'Apply').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: changed && _term != null ? _apply : null,
        ),
      ],
    );
  }
}

class _TermTile extends StatelessWidget {
  const _TermTile({
    required this.term,
    required this.selected,
    required this.onTap,
  });

  final PeriodTerm term;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: AppCard(
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        borderColor: selected ? c.primary : null,
        onTap: onTap,
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: selected ? c.primary : c.muted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    term.label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                  if (term.from != null && term.to != null)
                    Num(
                      '${term.from} → ${term.to}',
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                ],
              ),
            ),
            if (term.closed)
              Pill(L('مغلق', 'Closed').of(context), tone: Tone.muted),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: context.c.muted,
      ),
    ),
  );
}

/// شريط يظهر في شاشات الكتابة حين تكون الفترة مغلقة.
class ReadOnlyPeriodBanner extends StatelessWidget {
  const ReadOnlyPeriodBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.periodWritable) return const SizedBox.shrink();
    final c = context.c;
    final reason = app.period?.readOnlyReason;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        color: c.tone(Tone.warm).$1,
        borderColor: Colors.transparent,
        onTap: () => showPeriodSheet(context),
        child: Row(
          children: [
            Icon(
              Icons.lock_clock_rounded,
              size: 19,
              color: c.tone(Tone.warm).$2,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                (reason == null || reason.isEmpty)
                    ? L(
                        'الفصل المختار مغلق — للقراءة فقط.',
                        'This term is closed — read-only.',
                      ).of(context)
                    : reason,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: c.tone(Tone.warm).$2,
                  height: 1.5,
                ),
              ),
            ),
            Text(
              L('تغيير', 'Change').of(context),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: c.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
