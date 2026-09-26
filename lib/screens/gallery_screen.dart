import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'gallery_album_screen.dart';
import '../widgets/bidi_text.dart';

/// معرض صور المدرسة — ألبوم لكل مناسبة.
///
/// حق الإدارة يأتي من `can_manage`، وشعبة الألبوم من الخادم. الطالب وولي
/// الأمر لا يريان ألبوماً غير منشور أصلاً.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  late Future<({List<GalleryAlbum> albums, bool canManage})> _future = _load();

  Future<({List<GalleryAlbum> albums, bool canManage})> _load() =>
      context.read<Api>().listAlbums();

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<({List<GalleryAlbum> albums, bool canManage})>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            gridDelegate: _grid,
            itemCount: 6,
            itemBuilder: (_, _) => const Skeleton(height: 150, radius: 16),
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
            RefreshIndicator(
              onRefresh: () async => _reload(),
              child: d.albums.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 70),
                        EmptyState(
                          icon: Icons.photo_library_outlined,
                          title: s.noAlbums,
                        ),
                      ],
                    )
                  : GridView.builder(
                      padding: EdgeInsets.fromLTRB(
                        18,
                        2,
                        18,
                        d.canManage ? 92 : 24,
                      ),
                      gridDelegate: _grid,
                      itemCount: d.albums.length,
                      itemBuilder: (context, i) => _AlbumTile(
                        album: d.albums[i],
                        onTap: () async {
                          final changed = await Navigator.of(context)
                              .push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => GalleryAlbumScreen(
                                    albumId: d.albums[i].id,
                                  ),
                                ),
                              );
                          if (changed == true && mounted) _reload();
                        },
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  static const _grid = SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 2,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    childAspectRatio: 0.82,
  );
}

class _AlbumTile extends StatelessWidget {
  const _AlbumTile({required this.album, required this.onTap});

  final GalleryAlbum album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RemoteImage(
                    url:
                        album.coverImage ??
                        (album.photoUrls.isEmpty
                            ? null
                            : album.photoUrls.first),
                  ),
                  if (!album.isPublished)
                    PositionedDirectional(
                      top: 7,
                      start: 7,
                      child: Pill(s.draft, tone: Tone.warm),
                    ),
                  PositionedDirectional(
                    bottom: 7,
                    end: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Num(
                        '${album.photoCount}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    album.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    album.className ?? album.studentGroup ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                  if ((album.eventDate ?? '').isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Num(
                      album.eventDate!.length >= 10
                          ? album.eventDate!.substring(0, 10)
                          : album.eventDate!,
                      style: TextStyle(fontSize: 10.5, color: c.muted),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
