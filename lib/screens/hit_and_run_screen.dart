import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
import '../widgets/common.dart';
import '../widgets/format.dart';

/// Suivi du seed : Hit & Run en cours et temps de seed restant.
class HitAndRunScreen extends StatefulWidget {
  const HitAndRunScreen({super.key});

  @override
  State<HitAndRunScreen> createState() => _HitAndRunScreenState();
}

class _HitAndRunScreenState extends State<HitAndRunScreen> {
  String _scope = 'all';
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await context.read<ApiClient>().get('/hit-and-run', query: {'scope': _scope});
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  static String _duration(num? seconds) {
    if (seconds == null) return '—';
    final s = seconds.toInt();
    if (s <= 0) return 'terminé';
    final d = s ~/ 86400;
    final h = (s % 86400) ~/ 3600;
    final m = (s % 3600) ~/ 60;
    if (d > 0) return '$d j $h h';
    if (h > 0) return '$h h ${m.toString().padLeft(2, '0')}';
    return '$m min';
  }

  (String, Color) _status(String status) => switch (status) {
    'pending' => ('En cours', VeldraColors.gold),
    'cleared' => ('Validé', VeldraColors.success),
    'expired' => ('Infraction', VeldraColors.danger),
    'waived' => ('Levé par l’équipe', VeldraColors.accent),
    _ => (status, VeldraColors.textMuted),
  };

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final items = [for (final i in (d?['items'] as List? ?? const [])) Map<String, dynamic>.from(i as Map)];
    final stats = Map<String, dynamic>.from((d?['stats'] as Map?) ?? const {});

    return Scaffold(
      appBar: AppBar(title: const Text('Suivi du seed')),
      body: ReadableWidth(
        child: d == null
            ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Chaque téléchargement doit être partagé ${d['required_hours']} h dans les ${d['grace_days']} jours. '
                      'Au-delà, c’est un Hit & Run.',
                      style: TextStyle(color: VeldraColors.textMuted),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Pill('En cours : ${stats['pending'] ?? 0}', color: VeldraColors.gold),
                        Pill('Validés : ${stats['cleared'] ?? 0}', color: VeldraColors.success),
                        Pill('Infractions : ${stats['expired'] ?? 0}', color: VeldraColors.danger),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'all', label: Text('Tout')),
                        ButtonSegment(value: 'infractions', label: Text('Infractions')),
                      ],
                      selected: {_scope},
                      onSelectionChanged: (s) {
                        setState(() {
                          _scope = s.first;
                          _data = null;
                        });
                        _load();
                      },
                    ),
                    const SizedBox(height: 12),
                    if (items.isEmpty)
                      const SizedBox(
                        height: 240,
                        child: EmptyState(icon: Icons.verified_outlined, text: 'Rien à signaler : aucun Hit & Run.'),
                      ),
                    for (final h in items) _item(h),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _item(Map<String, dynamic> h) {
    final (label, color) = _status((h['status'] ?? '').toString());
    final required = (h['seedtime_required_seconds'] as num?)?.toDouble() ?? 0;
    final remaining = (h['seedtime_remaining_seconds'] as num?)?.toDouble();
    final pending = h['status'] == 'pending';
    final progress = required <= 0 || remaining == null ? null : ((required - remaining) / required).clamp(0.0, 1.0);
    final seeding = h['seed_state'] == 'seeding';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text((h['torrent_title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                Pill(label, color: color),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                if (h['category_name'] != null) h['category_name'].toString(),
                if (h['torrent_size'] != null) formatBytes((h['torrent_size'] as num).toInt()),
                if (pending && h['deadline_at'] != null) 'échéance le ${shortDateTime(h['deadline_at'].toString())}',
              ].join(' · '),
              style: TextStyle(color: VeldraColors.textMuted, fontSize: 12),
            ),
            if (pending) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    seeding ? Icons.cloud_upload : Icons.cloud_off,
                    size: 18,
                    color: seeding ? VeldraColors.success : VeldraColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(seeding ? 'En seed' : (h['seed_state'] == 'waiting' ? 'En attente de seed' : 'État du seed inconnu')),
                  const Spacer(),
                  Text('Reste ${_duration(remaining)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
              if (progress != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: progress, minHeight: 8, color: VeldraColors.success),
                ),
              ],
            ],
            if (!pending && (h['sanction_label'] ?? '').toString().isNotEmpty && h['status'] == 'expired') ...[
              const SizedBox(height: 6),
              Text('Sanction : ${h['sanction_label']}', style: const TextStyle(color: VeldraColors.danger, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}
