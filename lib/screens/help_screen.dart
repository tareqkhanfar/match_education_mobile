import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// مركز المساعدة: فيديوهات شرح وأسئلة شائعة عن استخدام النظام.
///
/// الخادم يرسل ما يخصّ دور المستخدم فقط. الإضافة والتعديل من حساب مدير
/// النظام على الويب؛ التطبيق يقرأ. الفيديو يُفتح في تطبيقه (YouTube…) أو في
/// المتصفح لملف مرفوع — أقرب لما يعرفه الناس من مشغّل داخل التطبيق.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  String _q = '';
  String _topic = '';

  Future<List<Map<String, dynamic>>> _load() =>
      context.read<Api>().helpArticles();

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _play(Map<String, dynamic> a) async {
    final api = context.read<Api>();
    api.markHelpViewed(a['name'] as String? ?? '');
    final file = (a['videoFile'] as String?) ?? '';
    final link = (a['videoUrl'] as String?) ?? '';
    final url = file.isNotEmpty ? api.client.fileUrl(file) : link;
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        showAppToast(
          context,
          L('تعذّر فتح الفيديو.', 'Could not open the video.').of(context),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 5,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, _) => const Skeleton(height: 74, radius: 16),
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: Strings.of(context).errGeneric,
            onRetry: _reload,
          );
        }
        final all = snap.data!;
        final topics = <String>{
          for (final a in all)
            if (((a['topic'] as String?) ?? '').isNotEmpty)
              a['topic'] as String,
        }.toList();
        final list = all.where((a) {
          final topic = (a['topic'] as String?) ?? '';
          if (_topic.isNotEmpty && topic != _topic) return false;
          if (_q.trim().isEmpty) return true;
          final hay =
              '${a['title'] ?? ''} $topic ${stripHtml((a['body'] as String?) ?? '')}';
          return hay.contains(_q.trim());
        }).toList();
        final videos = list.where((a) => a['kind'] == 'Video').toList();
        final faqs = list.where((a) => a['kind'] != 'Video').toList();

        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            children: [
              TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: L(
                    'ابحث: رصد العلامات، الحضور، كلمة المرور…',
                    'Search: marks, attendance, password…',
                  ).of(context),
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              if (topics.length > 1) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final t in ['', ...topics])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 7),
                          child: ChoiceChip(
                            label: Text(
                              t.isEmpty
                                  ? L('كل المواضيع', 'All topics').of(context)
                                  : t,
                            ),
                            selected: _topic == t,
                            onSelected: (_) => setState(() => _topic = t),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (list.isEmpty)
                EmptyState(
                  icon: Icons.support_rounded,
                  title: all.isEmpty
                      ? L(
                          'لا توجد مواد مساعدة بعد',
                          'No help material yet',
                        ).of(context)
                      : L('لا نتائج', 'No results').of(context),
                ),
              if (videos.isNotEmpty) ...[
                _Heading(
                  icon: Icons.play_circle_rounded,
                  text: L('فيديوهات الشرح', 'How-to videos').of(context),
                ),
                for (final a in videos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      radius: 16,
                      padding: const EdgeInsets.all(12),
                      onTap: () => _play(a),
                      child: Row(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: c.primary,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (a['title'] as String?) ?? '',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.fg,
                                  ),
                                ),
                                if (((a['topic'] as String?) ?? '').isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      a['topic'] as String,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: c.muted,
                                      ),
                                    ),
                                  ),
                                if (((a['body'] as String?) ?? '').isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      stripHtml(a['body'] as String),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        height: 1.5,
                                        color: c.muted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
              if (faqs.isNotEmpty) ...[
                _Heading(
                  icon: Icons.quiz_rounded,
                  text: L('الأسئلة الشائعة', 'Frequent questions').of(context),
                ),
                for (final a in faqs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      radius: 16,
                      padding: EdgeInsets.zero,
                      // The tile needs a Material of its own inside the card,
                      // or its tap ripple is painted underneath it.
                      child: Material(
                        type: MaterialType.transparency,
                        child: Theme(
                          data: Theme.of(
                            context,
                          ).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            onExpansionChanged: (open) {
                              if (open) {
                                context.read<Api>().markHelpViewed(
                                  a['name'] as String? ?? '',
                                );
                              }
                            },
                            leading: Icon(
                              Icons.help_outline_rounded,
                              color: c.primary,
                            ),
                            title: Text(
                              (a['title'] as String?) ?? '',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                            childrenPadding: const EdgeInsets.fromLTRB(
                              16,
                              0,
                              16,
                              14,
                            ),
                            expandedCrossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                stripHtml((a['body'] as String?) ?? ''),
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.7,
                                  color: c.fg,
                                ),
                              ),
                              if (((a['videoFile'] as String?) ?? '')
                                      .isNotEmpty ||
                                  ((a['videoUrl'] as String?) ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: OutlinedButton.icon(
                                    onPressed: () => _play(a),
                                    icon: const Icon(Icons.play_circle_rounded),
                                    label: Text(
                                      L(
                                        'شاهد الفيديو',
                                        'Watch the video',
                                      ).of(context),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: c.primary),
          const SizedBox(width: 7),
          Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
        ],
      ),
    );
  }
}
