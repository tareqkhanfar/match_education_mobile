import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// ألبوم واحد بصوره.
class GalleryAlbumScreen extends StatefulWidget {
  const GalleryAlbumScreen({super.key, required this.albumId});

  final String albumId;

  @override
  State<GalleryAlbumScreen> createState() => _GalleryAlbumScreenState();
}

class _GalleryAlbumScreenState extends State<GalleryAlbumScreen> {
  late Future<GalleryAlbum> _future = _load();

  Future<GalleryAlbum> _load() async =>
      GalleryAlbum.fromJson(await context.read<Api>().getAlbum(widget.albumId));

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: c.border)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: c.muted),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        title: Text(
          s.gallery,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
      ),
      body: FutureBuilder<GalleryAlbum>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              title: s.errGeneric,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }
          final a = snapshot.data!;
          final urls = a.photoUrls;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.title,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          if ((a.className ?? '').isNotEmpty)
                            Pill(a.className!, tone: Tone.info),
                          // السنة والفصل: ألبوم من عام مضى يجب أن يُقرأ كذلك.
                          if (a.term.isNotEmpty) Pill(a.term, tone: Tone.muted),
                          if (!a.isPublished) Pill(s.draft, tone: Tone.warm),
                        ],
                      ),
                      if ((a.eventDate ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Num(
                          a.eventDate!.length >= 10
                              ? a.eventDate!.substring(0, 10)
                              : a.eventDate!,
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ],
                      if ((a.description ?? '').isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          a.description!,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.8,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (urls.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 50),
                    child: EmptyState(
                      icon: Icons.photo_outlined,
                      title: s.noAlbums,
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 7,
                          crossAxisSpacing: 7,
                        ),
                    delegate: SliverChildBuilderDelegate(
                      childCount: urls.length,
                      (context, i) => GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PhotoViewer(urls: urls, initial: i),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: RemoteImage(url: urls[i]),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
