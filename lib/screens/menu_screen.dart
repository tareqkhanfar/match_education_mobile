import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../state/screen_usage.dart';
import '../theme/nav.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// القائمة: بطاقة المستخدم، بحث، ما يُستعمل فعلاً، ثم أقسام مطويّة.
///
/// المشكلة لم تكن عدد الشاشات بل أنها كانت معروضة كلها دفعة واحدة في درجين
/// كبيرين، فيقرأ المستخدم ستّاً وعشرين سطراً ليجد سطراً. الآن يرى خمسة رؤوس
/// أقسام في شاشة واحدة بلا تمرير — خريطةً كاملةً للتطبيق — ولا يفتح إلا
/// القسم الذي يريد. القسم الذي يفتحه يبقى مفتوحاً في المرّات القادمة.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, required this.onNavigate});

  final ValueChanged<AppScreen?> onNavigate;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  static const _openKey = 'menu_open_groups';

  final TextEditingController _search = TextEditingController();
  String _query = '';
  ScreenUsage? _usage;

  /// عناوين الأقسام المفتوحة — محفوظة بالعنوان لا بالترتيب، فإعادة ترتيب
  /// القوائم لاحقاً لا تفتح للمستخدم قسماً لم يفتحه.
  Set<String> _open = {};
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    ScreenUsage.load().then((u) {
      if (mounted) setState(() => _usage = u);
    });
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _open = (p.getStringList(_openKey) ?? const <String>[]).toSet();
        _restored = true;
      });
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open_(AppScreen? screen) {
    if (screen != null) _usage?.record(screen);
    widget.onNavigate(screen);
  }

  Future<void> _toggle(String title) async {
    setState(() {
      if (!_open.remove(title)) _open.add(title);
    });
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_openKey, _open.toList());
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final app = context.watch<AppState>();
    final session = app.session;
    final groups = menuGroupsByRole[app.role] ?? const <MenuGroup>[];

    final needle = _query.trim();
    final matches = needle.isEmpty
        ? null
        : [
            for (final g in groups)
              for (final e in g.items)
                if (_hit(context, e, g, needle)) (g, e),
          ];

    final all = <AppScreen, MenuEntry>{
      for (final g in groups)
        for (final e in g.items)
          if (e.screen != null) e.screen!: e,
    };
    final frequent = (_usage?.top() ?? const <AppScreen>[])
        .map((sc) => all[sc])
        .whereType<MenuEntry>()
        .toList();

    // قبل أن تُقرأ التفضيلات نفتح القسم الأول فقط: البدء بكل شيء مطويّ يجعل
    // الشاشة تبدو فارغة، والبدء بكل شيء مفتوح يعيد المشكلة نفسها.
    final openTitles = _restored
        ? _open
        : (groups.isEmpty ? <String>{} : {groups.first.title.of(context)});

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
      children: [
        AppCard(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Avatar(
                initials: session?.initials ?? '',
                image: session?.image,
                size: 48,
                fontSize: 15,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      session?.name ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      <String>[
                        s.roleLabel(app.role),
                        if (session?.academicYear?.isNotEmpty == true)
                          session!.academicYear!,
                      ].where((v) => v.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              // الإعدادات بدل الخروج: الخروج صار داخلها، وهو فعل نادر لا
              // يستحقّ زرّاً دائماً بجانب الاسم يُضغط بالخطأ.
              GestureDetector(
                onTap: () => _open_(AppScreen.settings),
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: c.border),
                  ),
                  child: Icon(
                    Icons.settings_rounded,
                    size: 19,
                    color: c.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          textInputAction: TextInputAction.search,
          style: TextStyle(fontSize: 13.5, color: c.fg),
          decoration: InputDecoration(
            hintText: s.menuSearchHint,
            hintStyle: TextStyle(fontSize: 13, color: c.muted),
            prefixIcon: Icon(Icons.search_rounded, size: 19, color: c.muted),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    icon: Icon(Icons.close_rounded, size: 17, color: c.muted),
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                  ),
            filled: true,
            fillColor: c.card,
            contentPadding: const EdgeInsets.symmetric(vertical: 2),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: c.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: c.primary),
            ),
          ),
        ),
        const SizedBox(height: 16),

        if (matches != null) ...[
          if (matches.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 34),
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: s.menuNoMatch,
                subtitle: s.menuNoMatchHint,
              ),
            )
          else
            // نتيجة البحث تحمل اسم قسمها: نتيجتان بالاسم نفسه في قسمين
            // مختلفين لا يفرّق بينهما شيء آخر.
            for (final (group, item) in matches)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _MenuRow(
                  entry: item,
                  caption: group.title.of(context),
                  onTap: () => _open_(item.screen),
                ),
              ),
        ] else ...[
          if (frequent.isNotEmpty) ...[
            _SectionLabel(text: s.menuFrequent),
            for (final item in frequent)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _MenuRow(
                  entry: item,
                  onTap: () => _open_(item.screen),
                  highlight: true,
                ),
              ),
            const SizedBox(height: 18),
          ],
          _SectionLabel(text: s.menuAllSections),
          for (final group in groups)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: _GroupTile(
                group: group,
                expanded: openTitles.contains(group.title.of(context)),
                onToggle: () => _toggle(group.title.of(context)),
                onOpen: _open_,
              ),
            ),
        ],
      ],
    );
  }

  /// البحث يشمل الاسمين العربي والإنجليزي واسم القسم: من يكتب "grades" أو
  /// "علامات" أو "التقييم" ينبغي أن يصل إلى الشاشة نفسها.
  bool _hit(BuildContext context, MenuEntry e, MenuGroup g, String needle) {
    final n = needle.toLowerCase();
    return e.label.ar.toLowerCase().contains(n) ||
        e.label.en.toLowerCase().contains(n) ||
        g.title.ar.toLowerCase().contains(n) ||
        g.title.en.toLowerCase().contains(n);
  }
}

/// رأس قسم قابل للطيّ، ومحتواه.
class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.group,
    required this.expanded,
    required this.onToggle,
    required this.onOpen,
  });

  final MenuGroup group;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<AppScreen?> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onToggle,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 13, 13, 13),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(group.icon, size: 19, color: c.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            group.title.of(context),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s.menuItemCount(group.items.length),
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: expanded ? 0.25 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        Icons.expand_more_rounded,
                        size: 22,
                        color: c.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Column(
              children: [
                Divider(height: 1, thickness: 1, color: c.border),
                for (final e in group.items)
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => onOpen(e.screen),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(15, 12, 13, 12),
                        child: Row(
                          children: [
                            Icon(e.icon, size: 19, color: c.muted),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                e.label.of(context),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.fg,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 19,
                              color: c.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            crossFadeState: expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 170),
            sizeCurve: Curves.easeOutCubic,
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(right: 2, bottom: 9),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.04,
          color: c.muted,
        ),
      ),
    );
  }
}

/// صف واحد في القائمة: أيقونة، اسم، سهم.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.entry,
    required this.onTap,
    this.highlight = false,
    this.caption,
  });

  final MenuEntry entry;
  final VoidCallback onTap;

  /// المستخدمة كثيراً تُميَّز بلون خفيف، لتُرى قبل أن تُقرأ.
  final bool highlight;

  /// اسم القسم — يُعرض في نتائج البحث فقط.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: highlight ? c.primary.withValues(alpha: 0.35) : c.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: highlight ? c.primary.withValues(alpha: 0.13) : c.bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(entry.icon, size: 18, color: c.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      entry.label.of(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                    if (caption != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        caption!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
