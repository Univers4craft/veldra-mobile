import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/content_api.dart';
import '../api/content_models.dart';
import '../screens/torrent_screen.dart';
import '../theme.dart';
import 'common.dart';
import 'format.dart';

/// Un torrent dans une liste : affiche, titre, pastilles, essaim.
class TorrentTile extends StatelessWidget {
  const TorrentTile({super.key, required this.torrent});
  final TorrentSummary torrent;

  @override
  Widget build(BuildContext context) {
    final t = torrent;
    final api = context.read<ContentApi>();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TorrentScreen(id: t.id, title: t.title),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 56,
                  height: 78,
                  child: t.preview == null
                      ? Container(
                          color: VeldraColors.surfaceRaised,
                          child: const Icon(Icons.movie_outlined, color: VeldraColors.textMuted),
                        )
                      : Image.network(
                          api.screenshotUrl(t.preview!),
                          headers: api.client.authHeaders,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(color: VeldraColors.surfaceRaised),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        if (t.category != null) Pill(t.category!, color: VeldraColors.textMuted),
                        if (t.freeleech) const Pill('Freeleech', color: VeldraColors.success),
                        if (t.exclusive) const Pill('Exclusif', color: VeldraColors.gold),
                        for (final l in t.labels.take(2)) Pill(l),
                      ],
                    ),
                    const SizedBox(height: 6),
                    DefaultTextStyle(
                      style: const TextStyle(fontSize: 12, color: VeldraColors.textMuted),
                      child: Row(
                        children: [
                          Text(formatBytes(t.sizeBytes)),
                          const SizedBox(width: 10),
                          const Icon(Icons.arrow_upward, size: 13, color: VeldraColors.success),
                          Text('${t.seeders}'),
                          const SizedBox(width: 6),
                          const Icon(Icons.arrow_downward, size: 13, color: VeldraColors.danger),
                          Text('${t.leechers}'),
                          const Spacer(),
                          if (t.favorite) const Icon(Icons.star, size: 15, color: VeldraColors.gold),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
