import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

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
                Row(
                  children: [
                    FilterChip(label: const Text('Freeleech'), selected: _freeleech, onSelected: (v) => setState(() => _freeleech = v)),
                    const SizedBox(width: 8),
                    FilterChip(label: const Text('Exclusivités'), selected: _exclusive, onSelected: (v) => setState(() => _exclusive = v)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      body: PagedList<TorrentSummary>(
        key: ValueKey('$_query|$_freeleech|$_exclusive|$_sort'),
        load: (page) => api.torrents(q: _query, page: page, freeleech: _freeleech, exclusive: _exclusive, sort: _sort),
        itemBuilder: (_, t) => TorrentTile(torrent: t),
        emptyIcon: Icons.search_off,
        emptyText: 'Aucun torrent ne correspond.',
      ),
    );
  }
}
