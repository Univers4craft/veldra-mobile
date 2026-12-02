import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/content_api.dart';
import '../api/content_models.dart';
import '../widgets/paged_list.dart';
import '../widgets/torrent_tile.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<ContentApi>();
    return Scaffold(
      appBar: AppBar(title: const Text('Favoris')),
      body: PagedList<TorrentSummary>(
        load: (page) => api.favorites(page: page),
        itemBuilder: (_, t) => TorrentTile(torrent: t),
        emptyIcon: Icons.star_outline,
        emptyText: 'Aucun favori pour l’instant. Touchez l’étoile d’une fiche pour l’ajouter.',
      ),
    );
  }
}
