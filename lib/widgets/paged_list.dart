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
    this.cached,
    this.columnWidth = 460,
  });

  final Future<Paged<T>> Function(int page) load;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final IconData emptyIcon;
  final String emptyText;
  final Widget? header;
  final EdgeInsets padding;

  /// Première page déjà connue, affichée pendant le chargement de la vraie.
  final Paged<T>? Function()? cached;

  /// Largeur visée d'une colonne : au-delà, la liste passe sur plusieurs colonnes.
  final double columnWidth;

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
    final first = widget.cached?.call();
    if (first != null) {
      _items.addAll(first.items);
      _stale = true;
    }
    refresh(keep: first != null);
  }

  /// Vrai tant que la liste affichée vient du cache.
  bool _stale = false;

  Future<void> refresh({bool keep = false}) async {
    _page = 0;
    _hasMore = true;
    if (!keep) _items.clear();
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
        if (_stale) {
          _items.clear();
          _stale = false;
        }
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
              // Grand écran : plusieurs colonnes, une ligne par groupe.
              child: LayoutBuilder(
                builder: (context, box) {
                  final cols = (box.maxWidth / widget.columnWidth).floor().clamp(1, 3);
                  final rows = (_items.length + cols - 1) ~/ cols;
                  return ListView.builder(
                    padding: widget.padding,
                    itemCount: rows + extra + (_hasMore ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (header != null && i == 0) return header;
                      final row = i - extra;
                      if (row >= rows) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      if (cols == 1) return widget.itemBuilder(context, _items[row]);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var c = 0; c < cols; c++)
                            Expanded(
                              child: row * cols + c < _items.length
                                  ? Padding(
                                      padding: EdgeInsets.only(left: c == 0 ? 0 : 6, right: c == cols - 1 ? 0 : 6),
                                      child: widget.itemBuilder(context, _items[row * cols + c]),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
    );
  }
}
