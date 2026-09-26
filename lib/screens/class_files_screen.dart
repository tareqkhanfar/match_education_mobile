import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/server_file.dart';
import '../widgets/bidi_text.dart';

/// ملفات الشعبة — ما نشره المعلّم لشعبة الطالب.
///
/// هذه **الباب الوحيد** للأسرة إلى مساحة ملفات المعلّم: الخادم يُرجع
/// المنشور لشعبتها فقط، وبقية دوال `drive` للمعلّمين.
class ClassFilesScreen extends StatefulWidget {
  const ClassFilesScreen({super.key});

  @override
  State<ClassFilesScreen> createState() => _ClassFilesScreenState();
}

class _ClassFilesScreenState extends State<ClassFilesScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() {
    // لا نسأل عن الشعبة أولاً: `attendance.my_groups` نقطةُ موظفين تردّ 403
    // على الطالب وولي الأمر، وهما وحدهما من تُفتح لهما هذه الشاشة. الخادم
    // يعرف شعبتهم من الجلسة، فنتركه يستنتجها.
    return context.read<Api>().classFiles();
  }

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final api = context.read<Api>();
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 5,
            separatorBuilder: (_, _) => const SizedBox(height: 9),
            itemBuilder: (_, _) => const Skeleton(height: 62, radius: 14),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.errGeneric,
            onRetry: _reload,
          );
        }
        final files = snapshot.data ?? const [];
        if (files.isEmpty) {
          return ListView(
            children: [
              const SizedBox(height: 60),
              EmptyState(
                icon: Icons.folder_open_outlined,
                title: s.noClassFiles,
              ),
            ],
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            itemCount: files.length,
            separatorBuilder: (_, _) => const SizedBox(height: 9),
            itemBuilder: (context, i) {
              final f = files[i];
              return AppCard(
                radius: 14,
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 12,
                ),
                onTap: () async {
                  final uri = Uri.tryParse(
                    api.client.fileUrl(f['file_url'] as String?),
                  );
                  if (uri != null) {
                    await openServerFile(
                      context,
                      f['file_url'] as String?,
                      name: (f['file_name'] ?? f['title']) as String?,
                    );
                  }
                },
                child: Row(
                  children: [
                    Icon(
                      Icons.insert_drive_file_rounded,
                      size: 19,
                      color: c.primary,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            (f['file_name'] ?? f['title'] ?? '') as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.fg,
                            ),
                          ),
                          if ((f['folder'] ?? f['course'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              '${f['folder'] ?? f['course']}',
                              style: TextStyle(fontSize: 11, color: c.muted),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(Icons.download_rounded, size: 17, color: c.muted),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
