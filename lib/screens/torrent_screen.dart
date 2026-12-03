import 'dart:io';

import '../notifications/notification_checker.dart';
import '../widgets/cached_image.dart';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api/api_exception.dart';
import '../api/content_api.dart';
import '../api/content_models.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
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
    NotificationChecker.dismissFor('/torrents/${widget.id}');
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

  Future<void> _vote(TorrentComment c) async {
    try {
      final r = await _api.voteComment(widget.id, c.id);
      if (mounted) {
        setState(() {
          c.voted = r.voted;
          c.votes = r.votes;
        });
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _reply(TorrentComment c) async {
    final text = await promptText(context, title: 'Répondre à ${c.author}', hint: 'Votre réponse…', action: 'Répondre');
    if (text == null) return;
    try {
      await _api.replyComment(widget.id, c.id, text);
      await _load();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _showNfo() async {
    try {
      final nfo = await _api.nfo(widget.id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('NFO')),
            body: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: SelectableText(nfo ?? '', style: const TextStyle(fontFamily: 'monospace', fontSize: 11, height: 1.15)),
              ),
            ),
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) toast(context, e.status == 404 ? 'Pas de NFO pour ce torrent.' : e.message);
    }
  }

  /// Récupère le `.torrent` (avec la clé du membre) et le propose aux
  /// applications du téléphone : client BitTorrent, fichiers, partage.
  Future<void> _download() async {
    try {
      final file = await _api.downloadTorrent(widget.id);
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/${file.filename}';
      await File(path).writeAsBytes(file.bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: 'application/x-bittorrent')],
          title: file.filename,
        ),
      );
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
          if (t != null && t.canDownload)
            IconButton(tooltip: 'Télécharger le .torrent', icon: const Icon(Icons.download), onPressed: _download),
          if (t != null) IconButton(tooltip: 'NFO', icon: const Icon(Icons.description_outlined), onPressed: _showNfo),
          if (t != null)
            IconButton(
              tooltip: t.favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
              icon: Icon(t.favorite ? Icons.star : Icons.star_outline, color: t.favorite ? VeldraColors.gold : null),
              onPressed: _toggleFavorite,
            ),
        ],
      ),
      body: ReadableWidth(
        child: t == null
            ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
            : RefreshIndicator(onRefresh: _load, child: _content(t)),
      ),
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
                child: CachedImage(
                  url: _api.screenshotUrl(t.screenshots[i]),
                  headers: _api.client.authHeaders,
                  fit: BoxFit.cover,
                  error: Container(width: 120, color: VeldraColors.surfaceRaised),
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
            if (!t.freeleech && _api.freeleechEvent.value != null)
              Pill('Freeleech · ${_api.freeleechEvent.value}', color: VeldraColors.success),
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
          style: TextStyle(color: VeldraColors.textMuted, fontSize: 13),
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
                trailing: Text(formatBytes(f.size), style: TextStyle(fontSize: 12, color: VeldraColors.textMuted)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Commentaires (${t.comments.total})', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (t.comments.items.isEmpty) Text('Aucun commentaire.', style: TextStyle(color: VeldraColors.textMuted)),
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
                        if (c.reply) Icon(Icons.subdirectory_arrow_right, size: 16, color: VeldraColors.textMuted),
                        Text(c.author, style: const TextStyle(fontWeight: FontWeight.w600)),
                        const Spacer(),
                        Text(shortDate(c.createdAt), style: TextStyle(fontSize: 12, color: VeldraColors.textMuted)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SiteHtml(c.html),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: t.canComment ? () => _vote(c) : null,
                          icon: Icon(c.voted ? Icons.thumb_up : Icons.thumb_up_alt_outlined, size: 16),
                          label: Text('${c.votes}'),
                        ),
                        if (t.canComment && !c.reply)
                          TextButton.icon(
                            onPressed: () => _reply(c),
                            icon: const Icon(Icons.reply, size: 16),
                            label: const Text('Répondre'),
                          ),
                      ],
                    ),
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
        Text(label, style: TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
      ],
    );
  }
}
