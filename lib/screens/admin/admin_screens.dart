import 'package:material_ui/material_ui.dart';

import '../../notifications/notification_checker.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/format.dart';
import 'admin_page.dart';
import 'pending_details.dart';

/// File des torrents à valider.
class AdminTorrentsScreen extends StatelessWidget {
  const AdminTorrentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Torrents à valider',
      load: (api) {
        NotificationChecker.dismissFor('/moderation/torrents');
        return api.get('/torrents');
      },
      builder: (context, data, a) {
        final items = listOf(data['items']);
        final seeds = Map<String, dynamic>.from((data['seeds'] as Map?) ?? const {});
        if (items.isEmpty) {
          return ListView(
            children: const [
              SizedBox(
                height: 300,
                child: EmptyState(icon: Icons.inbox, text: 'Aucun torrent en attente.'),
              ),
            ],
          );
        }
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final t in items)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(str(t['title']), style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        '${str(t['category_name'])} · ${formatBytes((t['size_bytes'] as num?)?.toInt() ?? 0)} · par ${str(t['uploader_name'])}',
                        style: TextStyle(color: VeldraColors.textMuted, fontSize: 12),
                      ),
                      if (seeds[str(t['id'])] != null) ...[
                        const SizedBox(height: 4),
                        Pill('Seed : ${str(seeds[str(t['id'])])}', color: VeldraColors.accent),
                      ],
                      PendingDetails(key: ValueKey('detail-${t['id']}'), id: (t['id'] as num).toInt()),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          FilledButton.icon(
                            onPressed: () => a.run((api) => api.post('/torrents/${t['id']}/valider'), done: 'Torrent mis en ligne.'),
                            icon: const Icon(Icons.check),
                            label: const Text('Valider'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final reason = await promptText(context, title: 'Motif du refus', action: 'Refuser');
                              if (reason != null) {
                                await a.run((api) => api.post('/torrents/${t['id']}/refuser', {'reason': reason}), done: 'Torrent refusé.');
                              }
                            },
                            icon: const Icon(Icons.close),
                            label: const Text('Refuser'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Signalements, par statut.
class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  String _status = 'open';

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      key: ValueKey(_status),
      title: 'Signalements',
      load: (api) {
        NotificationChecker.dismissFor('/moderation/signalements');
        return api.get('/signalements', query: {'statut': _status});
      },
      builder: (context, data, a) {
        final queue = Map<String, dynamic>.from(data['queue'] as Map);
        final reasons = Map<String, dynamic>.from((data['reasons'] as Map?) ?? const {});
        final counts = Map<String, dynamic>.from((queue['counts'] as Map?) ?? const {});
        final items = listOf(queue['items']);
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'open', label: Text('Ouverts (${counts['open'] ?? 0})')),
                ButtonSegment(value: 'handled', label: Text('Retenus (${counts['handled'] ?? 0})')),
                ButtonSegment(value: 'rejected', label: Text('Écartés (${counts['rejected'] ?? 0})')),
              ],
              selected: {_status},
              onSelectionChanged: (s) => setState(() => _status = s.first),
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const SizedBox(
                height: 200,
                child: EmptyState(icon: Icons.flag_outlined, text: 'Aucun signalement.'),
              ),
            for (final r in items)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.flag, color: VeldraColors.danger),
                  title: Text(str(reasons[str(r['reason'])] ?? r['reason'])),
                  subtitle: Text(
                    '${str(r['subject_type'])} #${r['subject_id']} · par ${str(r['reporter_name'])}\n${str(r['details'])}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  onTap: () async {
                    await Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => AdminReportScreen(id: (r['id'] as num).toInt())));
                    a.reload();
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class AdminReportScreen extends StatelessWidget {
  const AdminReportScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Signalement #$id',
      load: (api) => api.get('/signalements/$id'),
      builder: (context, data, a) {
        final r = Map<String, dynamic>.from(data['report'] as Map);
        final reasons = Map<String, dynamic>.from((data['reasons'] as Map?) ?? const {});
        final open = r['status'] == 'open';
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(str(reasons[str(r['reason'])] ?? r['reason']), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Objet : ${str(r['subject_type'])} #${r['subject_id']}'),
            Text('Le ${shortDateTime(str(r['created_at']))}', style: TextStyle(color: VeldraColors.textMuted)),
            const SizedBox(height: 12),
            if (str(r['details']).isNotEmpty)
              Card(
                child: Padding(padding: const EdgeInsets.all(12), child: Text(str(r['details']))),
              ),
            if (!open) ...[const SizedBox(height: 8), Text('Statut : ${str(r['status'])} · ${str(r['resolution'])}')],
            const SizedBox(height: 16),
            if (open && data['can_handle'] == true)
              Row(
                children: [
                  FilledButton(
                    onPressed: () async {
                      final res = await promptText(
                        context,
                        title: 'Signalement retenu',
                        hint: 'Mesure prise (facultatif)',
                        action: 'Retenir',
                      );
                      await a.run(
                        (api) => api.post('/signalements/$id/cloturer', {'decision': 'handled', 'resolution': res}),
                        done: 'Signalement retenu.',
                      );
                    },
                    child: const Text('Retenir'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () =>
                        a.run((api) => api.post('/signalements/$id/cloturer', {'decision': 'rejected'}), done: 'Signalement écarté.'),
                    child: const Text('Écarter'),
                  ),
                ],
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text('Notes du staff', style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    final note = await promptText(context, title: 'Ajouter une note', action: 'Ajouter');
                    if (note != null) await a.run((api) => api.post('/signalements/$id/notes', {'note': note}));
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Note'),
                ),
              ],
            ),
            for (final n in listOf(data['notes']))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(str(n['content'] ?? n['note'])),
                subtitle: Text('${str(n['author_name'])} · ${shortDateTime(str(n['created_at']))}'),
              ),
          ],
        );
      },
    );
  }
}

/// Avertissements.
class AdminWarningsScreen extends StatefulWidget {
  const AdminWarningsScreen({super.key});

  @override
  State<AdminWarningsScreen> createState() => _AdminWarningsScreenState();
}

class _AdminWarningsScreenState extends State<AdminWarningsScreen> {
  String _view = 'active';

  Future<void> _issue(BuildContext context, AdminActions a, Map<String, dynamic> levels) async {
    final user = TextEditingController();
    final reason = TextEditingController();
    String level = levels.keys.isEmpty ? '1' : levels.keys.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: const Text('Avertir un membre'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: user,
                decoration: const InputDecoration(labelText: 'Pseudo'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: level,
                items: [for (final e in levels.entries) DropdownMenuItem(value: e.key, child: Text('${e.key} · ${e.value}'))],
                onChanged: (v) => setState(() => level = v ?? level),
                decoration: const InputDecoration(labelText: 'Niveau'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reason,
                maxLength: 255,
                decoration: const InputDecoration(labelText: 'Motif'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Avertir')),
          ],
        ),
      ),
    );
    if (ok == true) {
      await a.run(
        (api) => api.post('/avertissements', {'username': user.text.trim(), 'level': int.parse(level), 'reason': reason.text.trim()}),
        done: 'Avertissement émis.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    Map<String, dynamic> levels = {};
    return AdminPage(
      key: ValueKey(_view),
      title: 'Avertissements',
      load: (api) => api.get('/avertissements', query: {'vue': _view}),
      floating: (context, a) => FloatingActionButton(onPressed: () => _issue(context, a, levels), child: const Icon(Icons.add)),
      builder: (context, data, a) {
        final d = Map<String, dynamic>.from(data['data'] as Map);
        levels = Map<String, dynamic>.from((data['levels'] as Map?) ?? const {});
        final counts = Map<String, dynamic>.from((d['counts'] as Map?) ?? const {});
        final items = listOf(d['items']);
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'active', label: Text('En cours (${counts['active'] ?? 0})')),
                ButtonSegment(value: 'history', label: Text('Historique (${counts['history'] ?? 0})')),
              ],
              selected: {_view},
              onSelectionChanged: (s) => setState(() => _view = s.first),
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const SizedBox(
                height: 200,
                child: EmptyState(icon: Icons.warning_amber, text: 'Aucun avertissement.'),
              ),
            for (final w in items)
              Card(
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: VeldraColors.gold.withValues(alpha: 0.2), child: Text(str(w['level']))),
                  title: Text(str(w['target_name'])),
                  subtitle: Text('${str(w['reason'])}\npar ${str(w['issuer_name'])} · ${shortDate(str(w['issued_at']))}'),
                  isThreeLine: true,
                  trailing: _view == 'active'
                      ? IconButton(
                          tooltip: 'Lever',
                          icon: const Icon(Icons.undo),
                          onPressed: () async {
                            if (await confirmAction(context, title: 'Lever cet avertissement ?', action: 'Lever')) {
                              await a.run((api) => api.post('/avertissements/${w['id']}/lever'), done: 'Avertissement levé.');
                            }
                          },
                        )
                      : null,
                ),
              ),
          ],
        );
      },
    );
  }
}
