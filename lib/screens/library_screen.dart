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
import 'staff/library_admin.dart';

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
  // Bumped after the office changes something, so both lists refetch.
  int _version = 0;

  void _changed() => setState(() => _version++);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final office = isBackOffice(context.watch<AppState>().role);
    final tabs = [
      office ? L('الإعارات', 'Loans').of(context) : s.myLoans,
      s.books,
    ];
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
          child: Stack(
            children: [
              IndexedStack(
                index: _tab,
                sizing: StackFit.expand,
                children: [
                  _LoansTab(
                    key: ValueKey('loans-$_version'),
                    onChanged: office ? _changed : null,
                  ),
                  _BooksTab(
                    key: ValueKey('books-$_version'),
                    onChanged: office ? _changed : null,
                  ),
                ],
              ),
              if (office && _tab == 1)
                Positioned(
                  bottom: 18,
                  left: 18,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final saved = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => const BookFormScreen(),
                        ),
                      );
                      if (saved == true) _changed();
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: Text(L('كتاب جديد', 'New book').of(context)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LoansTab extends StatelessWidget {
  const _LoansTab({super.key, this.onChanged});

  /// Set for the office: a loan still out can be closed.
  final VoidCallback? onChanged;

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
      itemBuilder: (context, l) => _LoanCard(
        loan: l,
        onTap: onChanged == null
            ? null
            : () => loanOfficeActions(context, l, onChanged: onChanged!),
      ),
    );
  }
}

class _LoanCard extends StatelessWidget {
  const _LoanCard({required this.loan, this.onTap});

  final LoanRow loan;
  final VoidCallback? onTap;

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
      onTap: onTap,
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
  const _BooksTab({super.key, this.onChanged});

  /// Set for the office: a book can be lent, edited or removed.
  final VoidCallback? onChanged;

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
        onTap: onChanged == null
            ? null
            : () => bookOfficeActions(context, b, onChanged: onChanged!),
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
