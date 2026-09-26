import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';

import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../theme/tokens.dart';
import 'kit.dart';
import 'bidi_text.dart';

/// الامتدادات التي يقبلها الخادم — نسخة من `ALLOWED_EXTENSIONS` في
/// `assignments.py`، ليُرفض الملف هنا قبل رحلة رفع فاشلة.
const allowedExtensions = {
  'pdf',
  'doc',
  'docx',
  'xls',
  'xlsx',
  'ppt',
  'pptx',
  'txt',
  'csv',
  'rtf',
  'odt',
  'png',
  'jpg',
  'jpeg',
  'gif',
  'webp',
  'bmp',
  'svg',
  'zip',
  'rar',
  '7z',
  'mp3',
  'wav',
  'm4a',
  'mp4',
  'webm',
  'mov',
};
const maxUploadBytes = 15 * 1024 * 1024;

class PickedFile {
  const PickedFile({
    required this.path,
    required this.name,
    required this.size,
  });
  final String path;
  final String name;
  final int size;
}

/// ملف مرفوع كما يعيده الخادم: `{file_url, file_name, file_size}`.
class UploadedFile {
  const UploadedFile({required this.url, required this.name, this.size});

  factory UploadedFile.fromJson(Map<String, dynamic> json) => UploadedFile(
    url: json.str('file_url', json.str('url')),
    name: json.str(
      'file_name',
      json.str('name', json.str('file_url').split('/').last),
    ),
    size: json.intOr('file_size'),
  );

  final String url;
  final String name;
  final int? size;

  Map<String, dynamic> toJson() => {
    'file_url': url,
    'file_name': name,
    if (size != null) 'file_size': size,
  };
}

/// يختار المستخدم مصدر المرفق: الكاميرا، أو الصور، أو ملف من الجهاز.
Future<List<PickedFile>> pickAttachments(
  BuildContext context, {
  bool multiple = true,
  bool imagesOnly = false,
  Set<String>? allowed,
  int? maxBytes,
}) async {
  final types = allowed ?? allowedExtensions;
  final limit = maxBytes ?? maxUploadBytes;
  final c = context.c;
  final source = await showAppSheet<String>(
    context,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: L('إضافة مرفق', 'Add attachment').of(context)),
        const SizedBox(height: 8),
        for (final (key, icon, label) in [
          (
            'camera',
            Icons.photo_camera_rounded,
            L('التقاط صورة', 'Take a photo'),
          ),
          (
            'gallery',
            Icons.photo_library_rounded,
            L('من الصور', 'From photos'),
          ),
          if (!imagesOnly)
            (
              'files',
              Icons.folder_open_rounded,
              L('ملف من الجهاز (PDF، Word…)', 'A file (PDF, Word…)'),
            ),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon, color: c.primary),
            title: Text(
              label.of(context),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: c.fg,
              ),
            ),
            onTap: () => Navigator.of(context).pop(key),
          ),
      ],
    ),
  );
  if (source == null || !context.mounted) return const [];

  final picked = <PickedFile>[];
  try {
    switch (source) {
      case 'camera':
        final shot = await ImagePicker().pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
          maxWidth: 2400,
        );
        if (shot != null) {
          picked.add(
            PickedFile(
              path: shot.path,
              name: shot.name,
              size: await shot.length(),
            ),
          );
        }
      case 'gallery':
        final shots = multiple
            ? await ImagePicker().pickMultiImage(
                imageQuality: 85,
                maxWidth: 2400,
              )
            : [
                ?await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 85,
                  maxWidth: 2400,
                ),
              ];
        for (final x in shots) {
          picked.add(
            PickedFile(path: x.path, name: x.name, size: await x.length()),
          );
        }
      case 'files':
        final result = await FilePicker.platform.pickFiles(
          allowMultiple: multiple,
          type: FileType.custom,
          allowedExtensions: types.toList(),
        );
        for (final f in result?.files ?? const <PlatformFile>[]) {
          final path = f.path;
          if (path != null) {
            picked.add(PickedFile(path: path, name: f.name, size: f.size));
          }
        }
    }
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        L(
          'تعذّر الوصول إلى الملفات. تحقّق من الأذونات.',
          'Could not open files. Check permissions.',
        ).of(context),
      );
    }
    return const [];
  }

  // ما يرفضه الخادم يُرفض هنا مع سببه.
  final ok = <PickedFile>[];
  for (final f in picked) {
    final ext = f.name.contains('.')
        ? f.name.split('.').last.toLowerCase()
        : '';
    if (!types.contains(ext)) {
      if (context.mounted) {
        showAppToast(
          context,
          '${f.name}: ${L('نوع ملف غير مسموح', 'file type not allowed').of(context)}',
        );
      }
      continue;
    }
    if (f.size > limit) {
      if (context.mounted) {
        final mb = (limit / 1024 / 1024).round();
        showAppToast(
          context,
          '${f.name}: ${L('أكبر من $mb ميغابايت', 'larger than $mb MB').of(context)}',
        );
      }
      continue;
    }
    ok.add(f);
  }
  return ok;
}

/// يرفع الملفات واحداً واحداً ويعيد ما نجح منها. الفاشل يُذكر باسمه.
Future<List<UploadedFile>> uploadPicked(
  BuildContext context,
  List<PickedFile> files,
  Future<Map<String, dynamic>> Function(String path) upload,
) async {
  final s = Strings.of(context);
  final done = <UploadedFile>[];
  for (final f in files) {
    try {
      final res = await upload(f.path);
      done.add(UploadedFile.fromJson(res));
    } on ApiError catch (e) {
      if (context.mounted) {
        showAppToast(context, '${f.name}: ${e.displayIn(s.isArabic)}');
      }
    } catch (_) {
      if (context.mounted) {
        showAppToast(context, '${f.name}: ${s.uploadFailed}');
      }
    }
  }
  return done;
}

/// المرفقات كرقائق قابلة للإزالة.
class AttachmentChips extends StatelessWidget {
  const AttachmentChips({super.key, required this.files, this.onRemove});

  final List<UploadedFile> files;
  final ValueChanged<UploadedFile>? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (files.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final f in files)
          InputChip(
            avatar: Icon(_iconFor(f.name), size: 17, color: c.primary),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 190),
              child: Text(
                f.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            onDeleted: onRemove == null ? null : () => onRemove!(f),
          ),
      ],
    );
  }
}

IconData _iconFor(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return switch (ext) {
    'pdf' => Icons.picture_as_pdf_rounded,
    'png' ||
    'jpg' ||
    'jpeg' ||
    'gif' ||
    'webp' ||
    'bmp' ||
    'svg' => Icons.image_rounded,
    'mp4' || 'mov' || 'webm' => Icons.movie_rounded,
    'mp3' || 'wav' || 'm4a' => Icons.audiotrack_rounded,
    'doc' || 'docx' || 'odt' || 'rtf' || 'txt' => Icons.description_rounded,
    'xls' || 'xlsx' || 'csv' => Icons.table_chart_rounded,
    _ => Icons.attach_file_rounded,
  };
}
