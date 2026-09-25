import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import 'kit.dart';

bool _isImage(String name) =>
    RegExp(r'\.(png|jpe?g|gif|webp|bmp)$', caseSensitive: false).hasMatch(name);

/// يفتح ملفاً مخزّناً على الخادم.
///
/// ملفات `/private/files` لا يعطيها الخادم إلا لجلسة موثّقة، والمتصفح الذي
/// كان التطبيق يفتحها فيه لا يحمل جلسة — فكان يعود بـ 403. هنا يُنزَّل الملف
/// بجلسة التطبيق إلى مجلده المؤقت ثم يُفتح في عارض الجهاز. الصور تُعرض داخل
/// التطبيق مباشرة، والروابط الخارجية تُفتح في المتصفح كما هي.
Future<void> openServerFile(
  BuildContext context,
  String? url, {
  String? name,
}) async {
  final s = Strings.of(context);
  if (url == null || url.trim().isEmpty) {
    showAppToast(context, s.noFileAttached);
    return;
  }
  final api = context.read<Api>();
  final resolved = api.client.fileUrl(url);
  final uri = Uri.tryParse(resolved);
  if (uri == null) {
    showAppToast(context, s.invalidLink);
    return;
  }
  final ours = Uri.tryParse(api.client.baseUrl)?.host == uri.host;
  if (!ours) {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      showAppToast(context, s.invalidLink);
    }
    return;
  }

  final fileName = (name != null && name.isNotEmpty)
      ? name
      : Uri.decodeComponent(uri.pathSegments.last);
  if (_isImage(fileName)) {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => PhotoViewer(urls: [url])));
    return;
  }

  showAppToast(context, L('جارٍ تنزيل الملف…', 'Downloading…').of(context));
  try {
    final res = await http
        .get(uri, headers: api.client.fileHeaders)
        .timeout(const Duration(seconds: 90));
    if (res.statusCode != 200) throw HttpException('${res.statusCode}');
    final dir = Directory(
      '${(await getTemporaryDirectory()).path}/match_files',
    );
    await dir.create(recursive: true);
    // اسم آمن: الشرطة المائلة في اسم مرفوع كانت ستصنع مجلداً.
    final safe = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final file = File('${dir.path}/$safe');
    await file.writeAsBytes(res.bodyBytes, flush: true);
    final opened = await OpenFilex.open(file.path);
    if (opened.type != ResultType.done && context.mounted) {
      showAppToast(
        context,
        opened.type == ResultType.noAppToOpen
            ? L(
                'لا يوجد تطبيق على الجهاز يفتح هذا النوع من الملفات.',
                'No app on this device opens this file type.',
              ).of(context)
            : L('تعذّر فتح الملف.', 'Could not open the file.').of(context),
      );
    }
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        L('تعذّر تنزيل الملف.', 'Could not download the file.').of(context),
      );
    }
  }
}

/// يطلب من الخادم ملفاً يولّده (كشف علامات، شهادة…) ويفتحه على الجهاز.
///
/// [method] مسار الدالة تحت `match_schools.api` (مثل
/// `export.export_report_card`). رفض الخادم يُعرض برسالته.
Future<void> downloadAndOpen(
  BuildContext context,
  String method,
  Map<String, dynamic> body, {
  required String fallbackName,
}) async {
  final s = Strings.of(context);
  final api = context.read<Api>();
  showAppToast(
    context,
    L('جارٍ تجهيز الملف…', 'Preparing the file…').of(context),
  );
  try {
    final file = await api.client.download(method, body);
    final dir = Directory(
      '${(await getTemporaryDirectory()).path}/match_files',
    );
    await dir.create(recursive: true);
    final name = (file.filename ?? fallbackName).replaceAll(
      RegExp(r'[\\/:*?"<>|]'),
      '_',
    );
    final out = File('${dir.path}/$name');
    await out.writeAsBytes(file.bytes, flush: true);
    final opened = await OpenFilex.open(out.path);
    if (opened.type != ResultType.done && context.mounted) {
      showAppToast(
        context,
        opened.type == ResultType.noAppToOpen
            ? L(
                'لا يوجد تطبيق على الجهاز يفتح هذا النوع من الملفات.',
                'No app on this device opens this file type.',
              ).of(context)
            : L('تعذّر فتح الملف.', 'Could not open the file.').of(context),
      );
    }
  } on ApiError catch (e) {
    if (context.mounted) showAppToast(context, e.displayIn(s.isArabic));
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        L('تعذّر تنزيل الملف.', 'Could not download the file.').of(context),
      );
    }
  }
}
