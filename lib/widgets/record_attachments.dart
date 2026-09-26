import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../api/staff_api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../theme/tokens.dart';
import 'attach_picker.dart';
import 'kit.dart';
import 'server_file.dart';
import 'teacher_kit.dart';
import 'bidi_text.dart';

/// مستندات سجلّ واحد (شهادة ميلاد، صورة هوية، كتاب انتقال، تقرير طبي…).
///
/// الملفات خاصة يقدّمها الخادم بفحص صلاحية، فتُفتح بجلسة التطبيق. أزرار
/// الرفع والحذف لا تظهر إلا حين يقول الخادم إن المستخدم يملك الكتابة
/// (`canWrite`) — لا أزرار تُعرض ثم تُرفض.
class RecordAttachments extends StatefulWidget {
  const RecordAttachments({
    super.key,
    required this.doctype,
    required this.name,
    this.title,
    this.emptyHint,
    this.hideWhenEmpty = false,
  });

  final String doctype;
  final String name;

  /// The heading; «المستندات» when not given.
  final L? title;

  /// What an editor is told when nothing is attached yet.
  final L? emptyHint;

  /// For readers: nothing at all rather than an empty box.
  final bool hideWhenEmpty;

  @override
  State<RecordAttachments> createState() => _RecordAttachmentsState();
}

class _RecordAttachmentsState extends State<RecordAttachments> {
  late Future<Map<String, dynamic>> _future = _load();
  bool _busy = false;

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().attachmentsOf(widget.doctype, widget.name);

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _upload(Map<String, dynamic> data) async {
    final api = context.read<Api>();
    final allowed = data.strs('allowed').toSet();
    final picked = await pickAttachments(
      context,
      allowed: allowed.isEmpty ? null : allowed,
      maxBytes: data.intOr('maxBytes'),
    );
    if (picked.isEmpty || !mounted) return;
    setState(() => _busy = true);
    var ok = 0;
    for (final f in picked) {
      try {
        await api.uploadRecordAttachment(widget.doctype, widget.name, f.path);
        ok++;
      } on ApiError catch (e) {
        if (mounted) {
          showAppToast(
            context,
            '${f.name}: ${e.displayIn(Strings.of(context).isArabic)}',
          );
        }
      } catch (_) {
        if (mounted) {
          showAppToast(
            context,
            '${f.name}: ${Strings.of(context).uploadFailed}',
          );
        }
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok > 0) {
      showAppToast(
        context,
        ok == 1
            ? L('تم رفع الملف', 'File uploaded').of(context)
            : L('تم رفع $ok ملفات', '$ok files uploaded').of(context),
      );
      _reload();
    }
  }

  Future<void> _delete(Map<String, dynamic> file) async {
    final ok = await confirmAction(
      context,
      title: L('حذف هذا المرفق؟', 'Delete this attachment?').of(context),
      body: L(
        '${file.str('fileName')} — لا يمكن التراجع عن هذا الإجراء.',
        '${file.str('fileName')} — this cannot be undone.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(context, () async {
      await api.deleteRecordAttachment(file.str('id'));
      return true;
    }, success: L('تم الحذف', 'Deleted').of(context));
    if (done == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Skeleton(height: 90, radius: 16);
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L(
              'تعذّر تحميل المستندات',
              'Could not load documents',
            ).of(context),
            onRetry: _reload,
          );
        }
        final data = snap.data!;
        final files = data.objs('attachments');
        final canWrite = data.flag('canWrite');
        if (files.isEmpty && !canWrite && widget.hideWhenEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionLabel(
              '${(widget.title ?? L('المستندات', 'Documents')).of(context)} (${files.length})',
              trailing: canWrite
                  ? TextButton.icon(
                      onPressed: _busy ? null : () => _upload(data),
                      icon: _busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.upload_file_rounded, size: 18),
                      label: Text(L('رفع', 'Upload').of(context)),
                    )
                  : null,
            ),
            if (files.isEmpty)
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Text(
                  canWrite
                      ? (widget.emptyHint ??
                                L(
                                  'لا مستندات بعد. ارفع شهادة الميلاد أو صورة الهوية أو أي وثيقة.',
                                  'No documents yet. Upload a birth certificate, ID or any document.',
                                ))
                            .of(context)
                      : L(
                          'لا مستندات مرفقة.',
                          'No documents attached.',
                        ).of(context),
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ),
            for (final f in files)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  onTap: () => openServerFile(
                    context,
                    f.strOr('url'),
                    name: f.strOr('fileName'),
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Row(
                    children: [
                      Icon(
                        _iconFor(f.str('extension')),
                        color: c.primary,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.str('fileName'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: c.fg,
                              ),
                            ),
                            Text(
                              [
                                f.str('sizeLabel'),
                                if (f.str('uploadedOn').length >= 10)
                                  f.str('uploadedOn').substring(0, 10),
                                f.str('uploadedBy'),
                              ].where((x) => x.isNotEmpty).join(' · ').bidi,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      if (canWrite)
                        IconButton(
                          tooltip: L('حذف', 'Delete').of(context),
                          onPressed: () => _delete(f),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: c.danger,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

IconData _iconFor(String ext) => switch (ext.toLowerCase()) {
  'jpg' ||
  'jpeg' ||
  'png' ||
  'webp' ||
  'gif' ||
  'bmp' ||
  'heic' ||
  'heif' ||
  'tif' ||
  'tiff' => Icons.image_rounded,
  'xls' || 'xlsx' || 'csv' => Icons.table_chart_rounded,
  'zip' => Icons.folder_zip_rounded,
  'pdf' => Icons.picture_as_pdf_rounded,
  _ => Icons.description_rounded,
};
