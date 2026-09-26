import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// أول ما يراه وليّ الأمر: أبناؤه، ويختار من يفتح ملفه.
///
/// وليّ أمر لثلاثة أبناء كان يدخل فيجد نفسه داخل ملفِ أحدهم دون أن يُسأل —
/// يُختار له الأول في القائمة — فيقرأ علامات ابن ويظنّها لآخر. الاختيار
/// الصريح أوّلاً يمنع ذلك، والصورة والشعبة والرقم هي ما يميّز الأخ عن أخيه.
class ChildPickerScreen extends StatelessWidget {
  const ChildPickerScreen({super.key, this.onPicked, this.showClose = false});

  /// يُستدعى بعد الاختيار — الغلاف يعيد بناء نفسه على الابن الجديد.
  final VoidCallback? onPicked;

  /// عند فتحها من داخل التطبيق للتبديل: تُغلق بالرجوع. عند الدخول أوّل مرّة
  /// لا مخرج منها إلا الاختيار، فلا زرّ إغلاق.
  final bool showClose;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final app = context.watch<AppState>();
    final kids = app.children;

    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.chooseChild,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          kids.isEmpty ? s.noChildrenHint : s.chooseChildHint,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.5,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (showClose)
                    GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: c.border),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 19,
                          color: c.muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: kids.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 30),
                        child: EmptyState(
                          icon: Icons.family_restroom_rounded,
                          title: s.noChildrenLinked,
                          subtitle: s.noChildrenHint,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                      itemCount: kids.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => _ChildCard(
                        child: kids[i],
                        selected: kids[i].id == app.activeChild,
                        onTap: () async {
                          await app.setActiveChild(kids[i].id);
                          onPicked?.call();
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({
    required this.child,
    required this.selected,
    required this.onTap,
  });

  final ChildRef child;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;

    return Material(
      color: c.card,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? c.primary : c.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              _Avatar(child: child),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      child.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        if (child.className != null &&
                            child.className!.isNotEmpty)
                          _Tag(
                            icon: Icons.meeting_room_rounded,
                            text: child.className!,
                          ),
                        // الرقم المدرسي غير مسجّل لأكثر الطلاب، فلا نعرض
                        // بطاقة فارغة مكانه.
                        if (child.number != null && child.number!.isNotEmpty)
                          _Tag(
                            icon: Icons.badge_rounded,
                            text: '${s.studentNumber} ${child.number}',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.chevron_right_rounded,
                size: selected ? 22 : 22,
                color: selected ? c.primary : c.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// صورة الابن، أو حرفا اسمه حين لا صورة له.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.child});

  final ChildRef child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    const size = 62.0;
    final has = child.image != null && child.image!.isNotEmpty;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: has
          ? RemoteImage(url: child.image, width: size, height: size)
          : Center(
              child: Text(
                child.initials,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: c.primary,
                ),
              ),
            ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: c.secondary,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: c.muted),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: c.muted,
            ),
          ),
        ],
      ),
    );
  }
}
