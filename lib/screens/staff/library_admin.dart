import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/accounts_api.dart';
import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/student_picker.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A loan still out: back on the shelf, or lost.
Future<void> loanOfficeActions(
  BuildContext context,
  LoanRow loan, {
  required VoidCallback onChanged,
}) async {
  if (loan.statusRaw != 'Issued' && loan.statusRaw != 'Overdue') return;
  final action = await showAppSheet<String>(
    context,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: loan.bookTitle),
        if ((loan.studentName ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(loan.studentName!),
          ),
        ListTile(
          leading: const Icon(Icons.assignment_return_rounded),
          title: Text(L('تم الإرجاع', 'Returned').of(context)),
          onTap: () => Navigator.of(context).pop('Returned'),
        ),
        ListTile(
          leading: Icon(
            Icons.report_gmailerrorred_rounded,
            color: context.c.danger,
          ),
          title: Text(L('مفقود', 'Lost').of(context)),
          onTap: () => Navigator.of(context).pop('Lost'),
        ),
      ],
    ),
  );
  if (action == null || !context.mounted) return;
  final res = await runAction(
    context,
    () => context.read<Api>().returnBook(loan.id, status: action),
  );
  if (res != null) onChanged();
}

/// A book: lend it, edit it, or remove it.
Future<void> bookOfficeActions(
  BuildContext context,
  BookRow book, {
  required VoidCallback onChanged,
}) async {
  final action = await showAppSheet<String>(
    context,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: book.title),
        ListTile(
          enabled: book.availableCopies > 0,
          leading: const Icon(Icons.outbox_rounded),
          title: Text(L('إعارة لطالب', 'Lend to a pupil').of(context)),
          subtitle: book.availableCopies > 0
              ? null
              : Text(L('لا نسخ متاحة', 'No copies available').of(context)),
          onTap: () => Navigator.of(context).pop('issue'),
        ),
        ListTile(
          leading: const Icon(Icons.edit_outlined),
          title: Text(L('تعديل', 'Edit').of(context)),
          onTap: () => Navigator.of(context).pop('edit'),
        ),
        ListTile(
          leading: Icon(Icons.delete_outline_rounded, color: context.c.danger),
          title: Text(
            L('حذف', 'Delete').of(context),
            style: TextStyle(color: context.c.danger),
          ),
          onTap: () => Navigator.of(context).pop('delete'),
        ),
      ],
    ),
  );
  if (action == null || !context.mounted) return;
  final api = context.read<Api>();
  switch (action) {
    case 'issue':
      final student = await pickStudent(
        context,
        title: L('إعارة «${book.title}»', 'Lend «${book.title}»').of(context),
      );
      if (student == null || !context.mounted) return;
      final now = DateTime.now();
      final due = await showDatePicker(
        context: context,
        helpText: L('تاريخ الإرجاع', 'Due back').of(context),
        initialDate: now.add(const Duration(days: 14)),
        firstDate: now,
        lastDate: now.add(const Duration(days: 180)),
      );
      if (due == null || !context.mounted) return;
      final res = await runAction(
        context,
        () => api.issueBook(
          book: book.id,
          student: student.id,
          dueDate: _iso(due),
        ),
      );
      if (res != null) onChanged();
    case 'edit':
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => BookFormScreen(book: book)),
      );
      if (saved == true) onChanged();
    case 'delete':
      final ok = await confirmAction(
        context,
        title: L('حذف الكتاب؟', 'Delete the book?').of(context),
        confirm: L('حذف', 'Delete').of(context),
        danger: true,
      );
      if (!ok || !context.mounted) return;
      final res = await runAction(context, () => api.deleteBook(book.id));
      if (res != null) onChanged();
  }
}

/// A book added or edited. Only the fields shown are sent, so what the web
/// holds beyond them (publisher, year, description…) is kept.
class BookFormScreen extends StatefulWidget {
  const BookFormScreen({super.key, this.book});

  final BookRow? book;

  @override
  State<BookFormScreen> createState() => _BookFormScreenState();
}

class _BookFormScreenState extends State<BookFormScreen> {
  late final _title = TextEditingController(text: widget.book?.title ?? '');
  late final _author = TextEditingController(text: widget.book?.author ?? '');
  late final _category = TextEditingController(
    text: widget.book?.category ?? '',
  );
  late final _shelf = TextEditingController(text: widget.book?.shelf ?? '');
  late final _copies = TextEditingController(
    text: '${widget.book?.totalCopies ?? 1}',
  );
  bool _saving = false;

  @override
  void dispose() {
    for (final x in [_title, _author, _category, _shelf, _copies]) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      showAppToast(
        context,
        L('العنوان مطلوب', 'A title is required').of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveBook({
        if (widget.book != null) 'id': widget.book!.id,
        'title': _title.text.trim(),
        'author': _author.text.trim(),
        'category': _category.text.trim(),
        'shelf': _shelf.text.trim(),
        'total_copies': int.tryParse(_copies.text.trim()) ?? 1,
      }),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return TeacherPage(
      title: widget.book == null
          ? L('كتاب جديد', 'New book').of(context)
          : L('تعديل الكتاب', 'Edit book').of(context),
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
          FieldLabel(L('العنوان', 'Title').of(context)),
          AppTextField(controller: _title),
          FieldLabel(L('المؤلف', 'Author').of(context)),
          AppTextField(controller: _author),
          FieldLabel(L('التصنيف', 'Category').of(context)),
          AppTextField(controller: _category),
          FieldLabel(L('الرف', 'Shelf').of(context)),
          AppTextField(controller: _shelf),
          FieldLabel(L('عدد النسخ', 'Copies').of(context)),
          AppTextField(controller: _copies, number: true),
        ],
      ),
    );
  }
}
