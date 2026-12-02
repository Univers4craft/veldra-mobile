import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/content_api.dart';
import '../api/content_models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/format.dart';

/// Fiche d'un torrent : captures, description, fichiers, commentaires.
class TorrentScreen extends StatefulWidget {
  const TorrentScreen({super.key, required this.id, required this.title});
  final int id;
  final String title;

  @override
  State<TorrentScreen> createState() => _TorrentScreenState();
}

class _TorrentScreenState extends State<TorrentScreen> {
  TorrentDetail? _torrent;
  String? _error;

  ContentApi get _api => context.read<ContentApi>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final t = await _api.torrent(widget.id);
      if (mounted) setState(() => _torrent = t);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _toggleFavorite() async {
    final t = _torrent;
    if (t == null) return;
    try {
      final fav = await _api.toggleFavorite(t.id);
      if (!mounted) return;
      setState(() => t.favorite = fav);
      toast(context, fav ? 'Ajouté aux favoris.' : 'Retiré des favoris.');
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<bool> _comment(String text) async {
    try {
      await _api.comment(widget.id, text);
      await _load();
      return true;
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _torrent;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (t != null)
            IconButton(
              tooltip: t.favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
              icon: Icon(t.favorite ? Icons.star : Icons.star_outline, color: t.favorite ? VeldraColors.gold : null),
              onPressed: _toggleFavorite,
            ),
        ],
      ),
      body: t == null
          ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _content(t)),
      bottomNavigationBar: t != null && t.canComment ? ReplyBar(hint: 'Ajouter un commentaire…', onSend: _comment) : null,
    );
  }

  Widget _content(TorrentDetail t) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (t.screenshots.isNotEmpty)
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: t.screenshots.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  _api.screenshotUrl(t.screenshots[i]),
                  headers: _api.client.authHeaders,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(width: 120, color: VeldraColors.surfaceRaised),
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        Text(t.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (t.category != null) Pill(t.category!, color: VeldraColors.textMuted),
            if (t.freeleech) const Pill('Freeleech', color: VeldraColors.success),
            if (t.exclusive) const Pill('Exclusif', color: VeldraColors.gold),
            for (final l in t.labels) Pill(l),
            for (final tag in t.tags) Pill('#$tag', color: VeldraColors.accent),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Stat(Icons.save_outlined, formatBytes(t.sizeBytes), 'Taille'),
                _Stat(Icons.arrow_upward, '${t.seeders}', 'Seeders', color: VeldraColors.success),
                _Stat(Icons.arrow_downward, '${t.leechers}', 'Leechers', color: VeldraColors.danger),
                _Stat(Icons.done_all, '${t.completed}', 'Terminés'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          [if (t.uploader != null) 'Par ${t.uploader}', if (t.team != null) t.team!, 'le ${shortDate(t.createdAt)}'].join(' · '),
          style: const TextStyle(color: VeldraColors.textMuted, fontSize: 13),
        ),
        if (t.descriptionHtml.isNotEmpty) ...[const SizedBox(height: 18), SiteHtml(t.descriptionHtml)],
        const SizedBox(height: 18),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('${t.files.length} fichier${t.files.length > 1 ? 's' : ''}'),
          children: [
            for (final f in t.files)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.insert_drive_file_outlined, size: 20),
                title: Text(f.path, style: const TextStyle(fontSize: 13)),
                trailing: Text(formatBytes(f.size), style: const TextStyle(fontSize: 12, color: VeldraColors.textMuted)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Commentaires (${t.comments.total})', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (t.comments.items.isEmpty) const Text('Aucun commentaire.', style: TextStyle(color: VeldraColors.textMuted)),
        for (final c in t.comments.items)
          Padding(
            padding: EdgeInsets.only(left: c.reply ? 24 : 0, bottom: 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(c.author, style: const TextStyle(fontWeight: FontWeight.w600)),
                        const Spacer(),
                        if (c.votes > 0) ...[
                          const Icon(Icons.thumb_up_alt_outlined, size: 14, color: VeldraColors.textMuted),
                          const SizedBox(width: 4),
                          Text('${c.votes}', style: const TextStyle(fontSize: 12, color: VeldraColors.textMuted)),
                          const SizedBox(width: 8),
                        ],
                        Text(shortDate(c.createdAt), style: const TextStyle(fontSize: 12, color: VeldraColors.textMuted)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SiteHtml(c.html),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.value, this.label, {this.color});
  final IconData icon;
  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 18, color: color ?? VeldraColors.textMuted),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(label, style: const TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
      ],
    );
  }
}
