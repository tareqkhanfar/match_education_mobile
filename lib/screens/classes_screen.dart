import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// الصفوف والمواد.
///
/// شاشة قراءة: الشعب مع نسبة الامتلاء وروستر كل شعبة، والمواد مع الصفوف
/// التي تُدرَّس فيها. الإنشاء والتعديل يبقيان على الويب حيث الشاشة أوسع.
class ClassesScreen extends StatefulWidget {
  const ClassesScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  late int _tab = widget.initialTab;
  late Future<List<ClassRow>> _classes = context.read<Api>().listClasses();
  late Future<List<SubjectRow>> _subjects = context.read<Api>().listSubjects();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final tabs = [s.sectionsTab, s.subjectsTab];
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
            children: [
              _ClassesTab(
                future: _classes,
                onRetry: () => setState(() {
                  _classes = context.read<Api>().listClasses();
                }),
              ),
              _SubjectsTab(
                future: _subjects,
                onRetry: () => setState(() {
                  _subjects = context.read<Api>().listSubjects();
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClassesTab extends StatelessWidget {
  const _ClassesTab({required this.future, required this.onRetry});

  final Future<List<ClassRow>> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<List<ClassRow>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: 5,
            separatorBuilder: (_, _) => const SizedBox(height: 11),
            itemBuilder: (_, _) => const Skeleton(height: 96, radius: 17),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.cannotLoadSections,
            onRetry: onRetry,
          );
        }
        final rows = snapshot.data ?? const <ClassRow>[];
        if (rows.isEmpty) {
          return EmptyState(
            icon: Icons.meeting_room_rounded,
            title: s.noSectionsFound,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const SizedBox(height: 11),
          itemBuilder: (context, i) => _ClassCard(row: rows[i]),
        );
      },
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.row});

  final ClassRow row;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final left = row.seatsLeft;
    // شعبة ممتلئة أو تجاوزت السعة تحتاج انتباه الإدارة.
    final tone = left == null
        ? Tone.muted
        : (left <= 0 ? Tone.danger : (left <= 3 ? Tone.warm : Tone.success));

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(15),
      onTap: () => showAppSheet<void>(context, child: _RosterSheet(row: row)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              Num(
                row.capacity > 0
                    ? '${row.students}/${row.capacity}'
                    : '${row.students}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: c.muted,
                ),
              ),
            ],
          ),
          if (row.homeroom != null && row.homeroom!.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              s.homeroomTeacher(row.homeroom!),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
          if (row.capacity > 0) ...[
            const SizedBox(height: 10),
            Meter(value: row.fillRatio, color: c.tone(tone).$2, height: 7),
          ],
          if (row.subjects.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              s.subjectsCount(row.subjects.length),
              style: TextStyle(fontSize: 11, color: c.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// روستر الشعبة، يُحمَّل عند الفتح فقط.
class _RosterSheet extends StatefulWidget {
  const _RosterSheet({required this.row});

  final ClassRow row;

  @override
  State<_RosterSheet> createState() => _RosterSheetState();
}

class _RosterSheetState extends State<_RosterSheet> {
  late final Future<List<RosterStudent>> _future = context
      .read<Api>()
      .classStudents(widget.row.name);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: widget.row.label),
          const SizedBox(height: 13),
          Flexible(
            child: FutureBuilder<List<RosterStudent>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    error: snapshot.error,
                    title: s.cannotLoadRoster,
                  );
                }
                final rows = snapshot.data ?? const <RosterStudent>[];
                if (rows.isEmpty) {
                  return EmptyState(
                    icon: Icons.person_off_rounded,
                    title: s.noStudentsInSection,
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final name = rows[i].name;
                    return AppCard(
                      radius: 14,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Monogram(monogram(name), size: 34, fontSize: 11),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: c.fg,
                              ),
                            ),
                          ),
                          if (rows[i].rollNumber != null)
                            Num(
                              '${rows[i].rollNumber}',
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SubjectsTab extends StatelessWidget {
  const _SubjectsTab({required this.future, required this.onRetry});

  final Future<List<SubjectRow>> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return FutureBuilder<List<SubjectRow>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: 6,
            separatorBuilder: (_, _) => const SizedBox(height: 11),
            itemBuilder: (_, _) => const Skeleton(height: 72, radius: 17),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.cannotLoadSubjects,
            onRetry: onRetry,
          );
        }
        final rows = snapshot.data ?? const <SubjectRow>[];
        if (rows.isEmpty) {
          return EmptyState(icon: Icons.menu_book_rounded, title: s.noSubjects);
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const SizedBox(height: 11),
          itemBuilder: (context, i) {
            final t = Strings.of(context);
            final s = rows[i];
            return AppCard(
              radius: 17,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.menu_book_rounded,
                      size: 19,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          s.grades.isEmpty
                              ? (s.department ?? '')
                              : t.gradesCount(s.grades.length),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
