import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../state/app_state.dart';
import '../widgets/kit.dart';
import '../widgets/moderation.dart';
import 'community_compose_screen.dart';
import 'community_post_screen.dart';
import '../widgets/bidi_text.dart';

/// خلاصة المدرسة — إنجازات الصف وأخباره.
///
/// حق النشر يأتي من `can_post`، وحق التعديل من `can_edit` لكل منشور. لا
/// نستنتج أياً منهما من دور المستخدم: إخفاء زر ليس منعاً.
class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  /// القناة المعروضة. الفراغ يعني "الكل".
  String _channel = '';
  List<FeedChannel> _channels = const [];

  late Future<({List<CommunityPost> posts, bool canPost})> _future = _load();

  Future<({List<CommunityPost> posts, bool canPost})> _load() => context
      .read<Api>()
      .communityFeed(course: _channel.isEmpty ? null : _channel);

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  void initState() {
    super.initState();
    _loadChannels();
    // قواعد المشاركة قبل أول قراءة لما كتبه الناس، لا بعدها.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      CommunityRulesGate.ensure(
        context,
        context.read<AppState>().session?.user ?? '',
      );
    });
  }

  /// القنوات تُجلب مرة واحدة وتُخزَّن.
  ///
  /// فشلها لا يُسقط الخلاصة: بلا شريط قنوات يبقى "الكل" وهو ما كان يُعرض
  /// قبل هذه الميزة أصلاً.
  Future<void> _loadChannels() async {
    try {
      final list = await context.read<Api>().communityChannels();
      if (mounted) setState(() => _channels = list);
    } catch (_) {
      // شريط القنوات زينة مفيدة، لا شرط لعرض المنشورات.
    }
  }

  void _pick(String key) {
    if (key == _channel) return;
    setState(() {
      _channel = key;
      _future = _load();
    });
  }

  Future<void> _open(CommunityPost p) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CommunityPostScreen(postId: p.id)),
    );
    if (changed == true && mounted) _reload();
  }

  Future<void> _like(CommunityPost p) async {
    try {
      await context.read<Api>().toggleLike(p.id);
      if (mounted) _reload();
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<({List<CommunityPost> posts, bool canPost})>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, _) => const Skeleton(height: 190, radius: 18),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.errGeneric,
            onRetry: _reload,
          );
        }
        final d = snapshot.data!;
        return Stack(
          children: [
            Column(
              children: [
                if (_channels.length > 2)
                  _ChannelBar(
                    channels: _channels,
                    selected: _channel,
                    onPick: _pick,
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      await _loadChannels();
                      _reload();
                    },
                    child: d.posts.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 70),
                              EmptyState(
                                icon: Icons.groups_2_rounded,
                                title: s.noPosts,
                                subtitle: s.noPostsHint,
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                              18,
                              2,
                              18,
                              d.canPost ? 92 : 24,
                            ),
                            itemCount: d.posts.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, i) => _PostCard(
                              post: d.posts[i],
                              onTap: () => _open(d.posts[i]),
                              onLike: () => _like(d.posts[i]),
                            ),
                          ),
                  ),
                ),
              ],
            ),
            if (d.canPost)
              Positioned(
                bottom: 18,
                left: 18,
                child: _Fab(
                  label: s.newPost,
                  onTap: () async {
                    final saved = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => const CommunityComposeScreen(),
                      ),
                    );
                    if (saved == true && mounted) _reload();
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Fab extends StatelessWidget {
  const _Fab({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.primary,
      borderRadius: BorderRadius.circular(18),
      elevation: 6,
      shadowColor: c.primary.withValues(alpha: 0.4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add_rounded, size: 19, color: Colors.white),
              const SizedBox(width: 7),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.post,
    required this.onTap,
    required this.onLike,
  });

  final CommunityPost post;
  final VoidCallback onTap;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final photos = post.photos
        .map((p) => (p['file_url'] ?? '') as String)
        .where((u) => u.isNotEmpty)
        .toList();

    return AppCard(
      radius: 18,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 11),
            child: Row(
              children: [
                Monogram(post.initials, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        post.authorName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        post.scopeLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ],
                  ),
                ),
                if (post.pinned)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, right: 6),
                    child: Icon(
                      Icons.push_pin_rounded,
                      size: 15,
                      color: c.warm,
                    ),
                  ),
                if (post.typeLabel.isNotEmpty)
                  Pill(post.typeLabel, tone: Tone.info),
              ],
            ),
          ),
          if (post.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 7),
              child: Text(
                post.title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  height: 1.4,
                  color: c.fg,
                ),
              ),
            ),
          if (post.plainBody.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Text(
                post.plainBody,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, height: 1.75, color: c.muted),
              ),
            ),
          if (photos.isNotEmpty) _PhotoStrip(urls: photos),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
            child: Row(
              children: [
                _Reaction(
                  icon: post.likedByMe
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: post.likedByMe ? c.danger : c.muted,
                  count: post.likes,
                  onTap: onLike,
                ),
                const SizedBox(width: 16),
                _Reaction(
                  icon: Icons.mode_comment_outlined,
                  color: c.muted,
                  count: post.comments,
                  onTap: onTap,
                ),
                const Spacer(),
                if (!post.isPublished)
                  Pill(s.draft, tone: Tone.muted)
                else
                  Num(
                    post.postedOn.length >= 10
                        ? post.postedOn.substring(0, 10)
                        : post.postedOn,
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// صورة واحدة تملأ العرض، وأكثر من ذلك شريط أفقي — الأقرب لما يتوقعه من
/// اعتاد خلاصات الصور.
class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({required this.urls});

  final List<String> urls;

  void _view(BuildContext context, int index) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PhotoViewer(urls: urls, initial: index),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (urls.length == 1) {
      return GestureDetector(
        onTap: () => _view(context, 0),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: RemoteImage(url: urls.first),
        ),
      );
    }
    return SizedBox(
      height: 170,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: urls.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) => GestureDetector(
          onTap: () => _view(context, i),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: RemoteImage(url: urls[i], width: 200, height: 170),
          ),
        ),
      ),
    );
  }
}

class _Reaction extends StatelessWidget {
  const _Reaction({
    required this.icon,
    required this.color,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 5),
          Num(
            '$count',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط القنوات فوق الخلاصة.
///
/// شرائح أفقية لا قائمة منسدلة: القنوات قليلة وتُقرأ بنظرة، والمنسدلة تخفي
/// أسماء المواد خلف ضغطة إضافية بينما هي نصف الفائدة.
class _ChannelBar extends StatelessWidget {
  const _ChannelBar({
    required this.channels,
    required this.selected,
    required this.onPick,
  });

  final List<FeedChannel> channels;
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
        itemCount: channels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, i) {
          final ch = channels[i];
          final active = ch.key == selected;
          return Material(
            color: active ? c.primary : c.card,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: () => onPick(ch.key),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: active ? c.primary : c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ch.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : c.fg,
                      ),
                    ),
                    if (ch.count > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? Colors.white.withValues(alpha: 0.22)
                              : c.bg,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          '${ch.count}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: active ? Colors.white : c.muted,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
