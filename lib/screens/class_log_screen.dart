import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// دفتر الحصص: ما جرى في كل حصة وما طُلب بعدها.
///
/// موجّه للأسرة بقدر ما هو للمدرسة — الطالب الغائب ووليّ أمره يعرفان ما
/// جرى دون الاعتماد على ذاكرة أحد. لذلك «الواجب المطلوب» مُبرز لا مدفون.
///
/// للأسرة يُرجع الخادم المنشور فقط، وملاحظات المعلّم الداخلية تصل `null`.
class ClassLogScreen extends StatefulWidget {
  const ClassLogScreen({super.key});

  @override
  State<ClassLogScreen> createState() => _ClassLogScreenState();
}

class _ClassLogScreenState extends State<ClassLogScreen> {
  late Future<List<ClassLogEntry>> _future = context.read<Api>().classLogs();

  void _reload() =>
      setState(() => _future = context.read<Api>().classLogs());

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<List<ClassLogEntry>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, _) => const Skeleton(height: 120, radius: 17),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.errGeneric,
            onRetry: _reload,
          );
        }
        final logs = snapshot.data ?? const <ClassLogEntry>[];
        if (logs.isEmpty) {
          return ListView(
            children: [
              const SizedBox(height: 60),
              EmptyState(
                icon: Icons.menu_book_outlined,
                title: s.noClassLogs,
              ),
            ],
          );
        }

        // خط زمني باليوم: يوم واحد قد يحمل عدة حصص.
        final byDay = <String, List<ClassLogEntry>>{};
        for (final l in logs) {
          byDay.putIfAbsent(l.date, () => []).add(l);
        }

        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              for (final day in byDay.entries) ...[
                _DayHeader(date: day.key),
                for (final log in day.value) ...[
                  _LogCard(log: log),
                  const SizedBox(height: 11),
                ],
                const SizedBox(height: 6),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.date});

  final String date;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9, top: 4),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Num(
            date.length >= 10 ? date.substring(0, 10) : date,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(child: Divider(color: c.border)),
        ],
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.log});

  final ClassLogEntry log;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final api = context.read<Api>();

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  log.topic.isEmpty ? (log.course ?? '') : log.topic,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                    color: c.fg,
                  ),
                ),
              ),
              if (log.timeRange.isNotEmpty)
                Num(
                  log.timeRange,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
            ],
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if ((log.course ?? '').isNotEmpty && log.topic.isNotEmpty)
                Pill(log.course!, tone: Tone.info),
              if ((log.groupName ?? log.studentGroup ?? '').isNotEmpty)
                Pill(
                  (log.groupName ?? log.studentGroup)!,
                  tone: Tone.muted,
                ),
              if (log.periodOrder != null)
                Pill('${s.period} ${log.periodOrder}', tone: Tone.muted),
            ],
          ),
          if (log.doneText.isNotEmpty) ...[
            const SizedBox(height: 11),
            Text(
              s.whatWasDone,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: c.muted,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              log.doneText,
              style: TextStyle(fontSize: 12.5, height: 1.8, color: c.fg),
            ),
          ],
          // الواجب المطلوب هو ما تبحث عنه الأسرة أولاً — يُبرز لا يُدفن.
          if (log.hasHomework) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                color: c.warmSoft,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.assignment_rounded,
                        size: 15,
                        color: c.warmFg,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        s.homeworkSet,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: c.warmFg,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    log.homeworkText,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.8,
                      color: c.fg,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (log.attachments.isNotEmpty) ...[
            const SizedBox(height: 11),
            for (final f in log.attachments)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: AppCard(
                  radius: 12,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 10,
                  ),
                  onTap: () async {
                    final uri = Uri.tryParse(
                      api.client.fileUrl(f['file_url'] as String?),
                    );
                    if (uri != null) {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                  },
                  child: Row(
                    children: [
                      Icon(
                        Icons.attach_file_rounded,
                        size: 16,
                        color: c.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          (f['file_name'] ?? f['file_url'] ?? '') as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: c.fg),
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
