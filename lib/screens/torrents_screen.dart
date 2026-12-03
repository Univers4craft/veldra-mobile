import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../api/content_api.dart';
import '../api/content_models.dart';
import '../widgets/paged_list.dart';
import '../widgets/torrent_tile.dart';
import 'favorites_screen.dart';

/// Catalogue : recherche et filtres simples.
class TorrentsScreen extends StatefulWidget {
  const TorrentsScreen({super.key});

  @override
  State<TorrentsScreen> createState() => _TorrentsScreenState();
}

class _TorrentsScreenState extends State<TorrentsScreen> {
  final _search = TextEditingController();
  String _query = '';
  bool _freeleech = false;
  Category? _category;

  Future<void> _pickCategory() async {
    final api = context.read<ContentApi>();
    List<Category> list;
    try {
      list = await api.categories();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
      return;
    }
    if (!mounted) return;
    final choice = await showModalBottomSheet<Category?>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(sheet).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(leading: const Icon(Icons.clear_all), title: const Text('Toutes les catégories'), onTap: () => Navigator.pop(sheet)),
              for (final c in list)
                ListTile(
                  contentPadding: EdgeInsets.only(left: 16.0 + c.depth * 20, right: 16),
                  title: Text(c.name),
                  trailing: Text('${c.count}', style: TextStyle(color: VeldraColors.textMuted)),
                  selected: c.slug == _category?.slug,
                  onTap: () => Navigator.pop(sheet, c),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(() => _category = choice);
  }

  bool _exclusive = false;
  String _sort = 'recent';
  Timer? _debounce;

  static const _sorts = {'recent': 'Plus récents', 'seeders': 'Plus de seeders', 'size': 'Plus gros', 'name': 'Par nom'};

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => setState(() => _query = value.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ContentApi>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Torrents'),
        actions: [
          IconButton(
            tooltip: 'Favoris',
            icon: const Icon(Icons.star_outline),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FavoritesScreen())),
          ),
          PopupMenuButton<String>(
            tooltip: 'Trier',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => [for (final e in _sorts.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(108),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Column(
              children: [
                TextField(
                  controller: _search,
                  onChanged: _onSearch,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(hintText: 'Rechercher un titre…', prefixIcon: Icon(Icons.search), isDense: true),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.category_outlined, size: 18),
                        label: Text(_category?.name ?? 'Catégorie'),
                        onPressed: _pickCategory,
                      ),
                      const SizedBox(width: 8),
                      FilterChip(label: const Text('Freeleech'), selected: _freeleech, onSelected: (v) => setState(() => _freeleech = v)),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Exclusivités'),
                        selected: _exclusive,
                        onSelected: (v) => setState(() => _exclusive = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: PagedList<TorrentSummary>(
        key: ValueKey('$_query|$_freeleech|$_exclusive|$_sort|${_category?.slug}'),
        load: (page) =>
            api.torrents(q: _query, page: page, freeleech: _freeleech, exclusive: _exclusive, sort: _sort, category: _category?.slug),
        cached: () => api.cachedTorrents(q: _query, freeleech: _freeleech, exclusive: _exclusive, sort: _sort, category: _category?.slug),
        header: FreeleechBanner(event: api.freeleechEvent),
        itemBuilder: (_, t) => TorrentTile(torrent: t),
        emptyIcon: Icons.search_off,
        emptyText: 'Aucun torrent ne correspond.',
      ),
    );
  }
}
