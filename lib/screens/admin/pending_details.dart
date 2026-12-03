import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/admin_api.dart';
import '../../api/api_exception.dart';
import '../../api/content_api.dart';
import '../../theme.dart';
import '../../widgets/cached_image.dart';
import '../../widgets/common.dart';
import '../../widgets/format.dart';
import 'admin_page.dart';

/// Panneau dépliable d'un torrent à valider : tout ce que l'auteur a fourni
/// (catégorie, attributs, identifiants TMDB/IMDb, description, NFO,
/// captures, fichiers), chargé seulement à l'ouverture.
class PendingDetails extends StatefulWidget {
  const PendingDetails({super.key, required this.id});
  final int id;

  @override
  State<PendingDetails> createState() => _PendingDetailsState();
}

class _PendingDetailsState extends State<PendingDetails> {
  Map<String, dynamic>? _t;
  String? _error;
  bool _loading = false;

  Future<void> _load() async {
    if (_t != null || _loading) return;
    setState(() => _loading = true);
    try {
      final api = context.read<AdminApi>();
      final data = await adminCall(context, api, () => api.get('/torrents/${widget.id}'));
      if (!mounted) return;
      setState(() {
        _t = Map<String, dynamic>.from((data?['torrent'] as Map?) ?? const {});
        _error = data == null ? 'Fiche indisponible.' : null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        leading: const Icon(Icons.fact_check_outlined),
        title: const Text('Tout ce qu’il a fourni', style: TextStyle(fontWeight: FontWeight.w600)),
        onExpansionChanged: (open) {
          if (open) _load();
        },
        children: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null) Text(_error!, style: const TextStyle(color: VeldraColors.danger)),
          if (_t != null) ..._content(context, _t!),
        ],
      ),
    );
  }

  List<Widget> _content(BuildContext context, Map<String, dynamic> t) {
    final content = context.read<ContentApi>();
    final attributes = listOf(t['attributes']);
    final tags = [for (final x in (t['tags'] as List? ?? const [])) x.toString()];
    final shots = [for (final x in (t['screenshots'] as List? ?? const [])) x.toString()];
    final files = listOf(t['files']);
    final nfo = (t['nfo'] ?? '').toString();
    final description = (t['description_html'] ?? '').toString();
    final ids = {'TMDB': t['tmdb_id'], 'IMDb': t['imdb_id'], 'TVDB': t['tvdb_id']}
      ..removeWhere((_, v) => v == null || '$v'.isEmpty || '$v' == '0');

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        title,
        style: TextStyle(color: VeldraColors.textMuted, fontWeight: FontWeight.w700, fontSize: 12),
      ),
    );

    return [
      _Line('Catégorie', [for (final c in (t['category_path'] as List? ?? const [])) c.toString()].join(' › ')),
      _Line('Auteur', str(t['uploader'])),
      _Line('Taille', '${formatBytes((t['size_bytes'] as num?)?.toInt() ?? 0)} · ${t['file_count'] ?? files.length} fichier(s)'),
      if (t['exclusive'] == true) const _Line('Exclusivité', 'oui'),
      if (ids.isNotEmpty) _Line('Identifiants', ids.entries.map((e) => '${e.key} ${e.value}').join(' · ')),
      if (attributes.isNotEmpty) ...[
        section('ATTRIBUTS'),
        for (final a in attributes) _Line(str(a['group']), [for (final v in (a['values'] as List? ?? const [])) v.toString()].join(', ')),
      ],
      if (tags.isNotEmpty) ...[
        section('ÉTIQUETTES'),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final tag in tags) Pill(tag, color: VeldraColors.primary)]),
      ],
      section('DESCRIPTION'),
      if (description.isEmpty) Text('Aucune description.', style: TextStyle(color: VeldraColors.danger)) else SiteHtml(description),
      if (shots.isNotEmpty) ...[
        section('CAPTURES (${shots.length})'),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: shots.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CachedImage(
                url: content.screenshotUrl(shots[i]),
                headers: content.client.authHeaders,
                error: Container(width: 100, color: VeldraColors.surfaceRaised),
              ),
            ),
          ),
        ),
      ] else ...[
        section('CAPTURES'),
        Text('Aucune capture.', style: TextStyle(color: VeldraColors.textMuted)),
      ],
      section('NFO'),
      if (nfo.isEmpty)
        Text('Aucun NFO.', style: TextStyle(color: VeldraColors.textMuted))
      else
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxHeight: 260),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: VeldraColors.surfaceRaised, borderRadius: BorderRadius.circular(8)),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: SelectableText(nfo, style: const TextStyle(fontFamily: 'monospace', fontSize: 10, height: 1.15)),
            ),
          ),
        ),
      section('FICHIERS (${files.length})'),
      for (final f in files.take(40))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(str(f['path']), style: const TextStyle(fontSize: 12))),
              const SizedBox(width: 8),
              Text(formatBytes((f['size_bytes'] as num?)?.toInt() ?? 0), style: TextStyle(fontSize: 12, color: VeldraColors.textMuted)),
            ],
          ),
        ),
      if (files.length > 40) Text('… et ${files.length - 40} autres', style: TextStyle(color: VeldraColors.textMuted, fontSize: 12)),
    ];
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: TextStyle(color: VeldraColors.textMuted, fontSize: 13)),
          ),
          Expanded(child: SelectableText(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
