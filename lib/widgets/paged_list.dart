import 'package:material_ui/material_ui.dart';

import '../api/api_exception.dart';
import '../api/content_models.dart';
import 'common.dart';

/// Liste paginée avec chargement au défilement et « tirer pour rafraîchir ».
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.load,
    required this.itemBuilder,
    required this.emptyIcon,
    required this.emptyText,
    this.header,
    this.padding = const EdgeInsets.all(12),
  });

  final Future<Paged<T>> Function(int page) load;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final IconData emptyIcon;
  final String emptyText;
  final Widget? header;
  final EdgeInsets padding;

  @override
  State<PagedList<T>> createState() => PagedListState<T>();
}

class PagedListState<T> extends State<PagedList<T>> {
  final List<T> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    _page = 0;
    _hasMore = true;
    _items.clear();
    await _next();
  }

  Future<void> _next() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.load(_page + 1);
      if (!mounted) return;
      setState(() {
        _page = result.page;
        _hasMore = result.hasMore;
        _items.addAll(result.items);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty && _error != null) {
      return ErrorState(message: _error!, onRetry: refresh);
    }
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final header = widget.header;
    final extra = header == null ? 0 : 1;

    return RefreshIndicator(
      onRefresh: refresh,
      child: _items.isEmpty
          ? ListView(
              children: [
                ?header,
                SizedBox(
                  height: 300,
                  child: EmptyState(icon: widget.emptyIcon, text: widget.emptyText),
                ),
              ],
            )
          : NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.pixels > n.metrics.maxScrollExtent - 400) _next();
                return false;
              },
              child: ListView.builder(
                padding: widget.padding,
                itemCount: _items.length + extra + (_hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (header != null && i == 0) return header;
                  final index = i - extra;
                  if (index >= _items.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return widget.itemBuilder(context, _items[index]);
                },
              ),
            ),
    );
  }
}
