import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/paged_list.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';

/// المكتبة: الكتب المتاحة واستعارات الطالب.
///
/// العائلة ترى استعاراتها فقط — الباك اند يحصر النطاق، فلا نمرّر الطالب
/// إلا حين يختار ولي الأمر ابناً بعينه.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final tabs = [s.myLoans, s.books];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _tab ? c.primarySoft : c.card,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: i == _tab ? c.primary : c.border,
                        ),
                      ),
                      child: Text(
                        tabs[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: i == _tab ? c.primary : c.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 13),
        Expanded(
          child: IndexedStack(
            index: _tab,
            sizing: StackFit.expand,
            children: const [_LoansTab(), _BooksTab()],
          ),
        ),
      ],
    );
  }
}

class _LoansTab extends StatelessWidget {
  const _LoansTab();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final api = context.read<Api>();
    final student = context.watch<AppState>().viewedStudent;
    return PagedList<LoanRow>(
      key: ValueKey(student),
      emptyTitle: s.noLoans,
      emptySubtitle: s.loansAppearHere,
      errorTitle: s.cannotLoadLoans,
      fetch: (page, _) async {
        final r = await api.listLoans(page: page, student: student);
        return (items: r.items, total: r.total);
      },
      itemBuilder: (context, l) => _LoanCard(loan: l),
    );
  }
}

class _LoanCard extends StatelessWidget {
  const _LoanCard({required this.loan});

  final LoanRow loan;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    // المتأخرة أهم ما يريد ولي الأمر رؤيته.
    final tone = loan.isOverdue
        ? Tone.danger
        : (loan.isReturned ? Tone.muted : Tone.success);
    final (bg, fg) = c.tone(tone);

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(14),
      borderColor: loan.isOverdue ? fg : null,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.menu_book_rounded, size: 19, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  loan.bookTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 4),
                Num(
                  [
                    if (loan.issueDate != null) s.borrowedOn(loan.issueDate!),
                    if (loan.dueDate != null) s.returnBy(loan.dueDate!),
                  ].join(' · ').bidi,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Pill(loan.status, tone: tone),
        ],
      ),
    );
  }
}

class _BooksTab extends StatelessWidget {
  const _BooksTab();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final api = context.read<Api>();
    final c = context.c;
    return PagedList<BookRow>(
      searchHint: s.searchBook,
      emptyTitle: s.noBooks,
      errorTitle: s.cannotLoadBooks,
      fetch: (page, search) async {
        final r = await api.listBooks(page: page, search: search);
        return (items: r.items, total: r.total);
      },
      itemBuilder: (context, b) => AppCard(
        radius: 17,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.secondary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.book_rounded, size: 19, color: c.muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    b.title,
                    maxLines: 2,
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
                      b.author,
                      b.shelf,
                    ].where((v) => v != null && v.isNotEmpty).join(' · ').bidi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Pill(
              b.isAvailable
                  ? s.availableCopies(b.availableCopies)
                  : s.unavailable,
              tone: b.isAvailable ? Tone.success : Tone.muted,
            ),
          ],
        ),
      ),
    );
  }
}
