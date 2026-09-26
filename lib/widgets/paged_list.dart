import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../theme/tokens.dart';
import 'kit.dart';

/// قائمة مقسّمة إلى صفحات مع بحث.
///
/// تُحمّل الصفحة التالية عند اقتراب المستخدم من النهاية بدل انتظار وصوله
/// إليها، فيبقى التمرير سلساً بلا توقّف. البحث مؤجَّل (debounce) حتى لا
/// نرسل طلباً على كل حرف.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    required this.emptyTitle,
    required this.errorTitle,
    this.emptySubtitle,
    this.searchHint,
    this.header,
    this.pageSize = 25,
  });

  /// تجلب صفحة واحدة. `page` يبدأ من 1.
  final Future<({List<T> items, int total})> Function(int page, String? search)
  fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String emptyTitle;
  final String? emptySubtitle;
  final String errorTitle;

  /// حين يُمرَّر يظهر حقل بحث في الأعلى.
  final String? searchHint;

  /// عنصر يظهر فوق القائمة (عدّادات مثلاً).
  final Widget? header;
  final int pageSize;

  @override
  State<PagedList<T>> createState() => PagedListState<T>();
}

class PagedListState<T> extends State<PagedList<T>> {
  final _controller = ScrollController();
  final _searchController = TextEditingController();

  final List<T> _items = [];
  int _page = 1;
  int _total = 0;
  String? _search;
  bool _loading = false;
  bool _loadingMore = false;
  Object? _error;

  /// المؤقّت الذي يؤجّل البحث ريثما يتوقّف المستخدم عن الكتابة.
  DateTime _lastKeystroke = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _hasMore => _items.length < _total;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _first();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_controller.hasClients || _loadingMore || _loading || !_hasMore) {
      return;
    }
    // 400 بكسل قبل النهاية: وقت كافٍ لوصول الصفحة قبل أن يبلغها المستخدم.
    if (_controller.position.pixels >=
        _controller.position.maxScrollExtent - 400) {
      _more();
    }
  }

  Future<void> _first() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.fetch(1, _search);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(r.items);
        _total = r.total;
        _page = 1;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _more() async {
    setState(() => _loadingMore = true);
    try {
      final r = await widget.fetch(_page + 1, _search);
      if (!mounted) return;
      setState(() {
        _items.addAll(r.items);
        _total = r.total;
        _page += 1;
        _loadingMore = false;
      });
    } catch (_) {
      // فشل صفحة إضافية لا يمسح ما عُرض؛ نتوقّف بهدوء ويعيد المستخدم
      // المحاولة بالتمرير مجدداً.
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  /// يُستدعى من الخارج بعد عملية كتابة لإعادة التحميل.
  Future<void> reload() => _first();

  void _onSearchChanged(String value) {
    final now = DateTime.now();
    _lastKeystroke = now;
    Future.delayed(const Duration(milliseconds: 400), () {
      // نُنفّذ فقط إن لم يكتب المستخدم حرفاً آخر خلال المهلة.
      if (!mounted || _lastKeystroke != now) return;
      final next = value.trim().isEmpty ? null : value.trim();
      if (next == _search) return;
      _search = next;
      _first();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (widget.searchHint != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: SearchBox(
              controller: _searchController,
              hint: widget.searchHint!,
              onChanged: _onSearchChanged,
            ),
          ),
          const SizedBox(height: 13),
        ],
        if (widget.header != null) ...[
          widget.header!,
          const SizedBox(height: 13),
        ],
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    if (_loading) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
        itemCount: 6,
        separatorBuilder: (_, _) => const SizedBox(height: 11),
        itemBuilder: (_, _) => const Skeleton(height: 74, radius: 17),
      );
    }
    if (_error != null && _items.isEmpty) {
      return ErrorView(
        error: _error,
        title: widget.errorTitle,
        onRetry: _first,
      );
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _first,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          children: [
            const SizedBox(height: 40),
            EmptyState(
              icon: Icons.search_off_rounded,
              title: _search != null
                  ? Strings.of(context).noSearchResults
                  : widget.emptyTitle,
              subtitle: _search != null ? null : widget.emptySubtitle,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _first,
      child: ListView.separated(
        controller: _controller,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
        // عنصر إضافي في النهاية لمؤشّر تحميل الصفحة التالية.
        itemCount: _items.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 11),
        itemBuilder: (context, i) {
          if (i >= _items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              ),
            );
          }
          return widget.itemBuilder(context, _items[i]);
        },
      ),
    );
  }
}

/// حقل البحث الموحّد أعلى القوائم.
class SearchBox extends StatelessWidget {
  const SearchBox({
    super.key,
    this.controller,
    required this.hint,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 19, color: c.muted),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              textInputAction: TextInputAction.search,
              style: TextStyle(fontSize: 13, color: c.fg),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                hintText: hint,
                hintStyle: TextStyle(fontSize: 13, color: c.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
