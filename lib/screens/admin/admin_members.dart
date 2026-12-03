import 'package:material_ui/material_ui.dart';

import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/format.dart';
import 'admin_page.dart';

/// Recherche de membres.
class AdminMembersScreen extends StatefulWidget {
  const AdminMembersScreen({super.key});

  @override
  State<AdminMembersScreen> createState() => _AdminMembersScreenState();
}

class _AdminMembersScreenState extends State<AdminMembersScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      key: ValueKey(_query),
      title: 'Membres',
      load: (api) => api.get('/membres', query: {if (_query.isNotEmpty) 'q': _query}),
      builder: (context, data, a) {
        final items = listOf(data['items']);
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            TextField(
              decoration: const InputDecoration(hintText: 'Rechercher un pseudo…', prefixIcon: Icon(Icons.search), isDense: true),
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => setState(() => _query = v.trim()),
            ),
            const SizedBox(height: 10),
            Text('${data['total'] ?? items.length} membre(s)', style: const TextStyle(color: VeldraColors.textMuted)),
            for (final u in items)
              Card(
                child: ListTile(
                  title: Text(str(u['username'])),
                  subtitle: Text('${str(u['role_name'])} · niveau ${u['level']} · inscrit le ${shortDate(str(u['created_at']))}'),
                  trailing: (u['restriction_level'] as num? ?? 0) > 0 ? const Icon(Icons.block, color: VeldraColors.danger) : null,
                  onTap: () async {
                    await Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => AdminMemberScreen(id: (u['id'] as num).toInt())));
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

/// Dossier d'un membre : statistiques, restriction, rôle, interdictions, notes.
class AdminMemberScreen extends StatelessWidget {
  const AdminMemberScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Dossier du membre',
      load: (api) => api.get('/membres/$id'),
      builder: (context, data, a) {
        final d = Map<String, dynamic>.from(data['dossier'] as Map);
        final user = Map<String, dynamic>.from(d['user'] as Map);
        final role = Map<String, dynamic>.from((d['role'] as Map?) ?? const {});
        final trust = Map<String, dynamic>.from((d['trust'] as Map?) ?? const {});
        final levels = [for (final l in (data['levels'] as List? ?? const [])) l.toString()];
        final roles = listOf(data['roles']);
        final bans = [for (final b in listOf(d['module_bans'])) str(b['module'])];

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(str(user['username']), style: Theme.of(context).textTheme.headlineSmall),
            Text('${str(role['display_name'])} · ${str(d['restriction_label'])}', style: const TextStyle(color: VeldraColors.textMuted)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Pill('Ratio ${d['ratio'] ?? '∞'}'),
                Pill('Envoyé ${formatBytes((d['effective_upload'] as num?)?.toInt() ?? 0)}', color: VeldraColors.success),
                Pill('Reçu ${formatBytes((d['downloaded'] as num?)?.toInt() ?? 0)}', color: VeldraColors.danger),
                Pill('${formatPoints((d['bonus_points'] as num?)?.toDouble() ?? 0)} pts', color: VeldraColors.gold),
                Pill('${d['seniority_days']} jours'),
                if (trust.isNotEmpty) Pill('Confiance ${trust['score']} · ${str(trust['risk_label'])}', color: VeldraColors.accent),
              ],
            ),
            const SizedBox(height: 20),
            if (data['can_restrict'] == true)
              _Section(
                title: 'Restriction',
                child: DropdownButtonFormField<int>(
                  initialValue: (user['restrictionLevel'] as num?)?.toInt() ?? 0,
                  items: [for (var i = 0; i < levels.length; i++) DropdownMenuItem(value: i, child: Text('$i · ${levels[i]}'))],
                  onChanged: (v) async {
                    if (v == null) return;
                    final reason = await promptText(
                      context,
                      title: 'Motif',
                      hint: 'Visible dans le journal de modération',
                      action: 'Appliquer',
                    );
                    await a.run(
                      (api) => api.post('/membres/$id/restriction', {'level': v, 'reason': reason}),
                      done: 'Restriction mise à jour.',
                    );
                  },
                ),
              ),
            if (data['can_manage_roles'] == true)
              _Section(
                title: 'Rôle principal',
                child: DropdownButtonFormField<int>(
                  initialValue: (role['id'] as num?)?.toInt(),
                  items: [for (final r in roles) DropdownMenuItem(value: (r['id'] as num).toInt(), child: Text(str(r['display_name'])))],
                  onChanged: (v) async {
                    if (v == null) return;
                    if (await confirmAction(context, title: 'Changer le rôle ?', action: 'Changer')) {
                      await a.run((api) => api.post('/membres/$id/role', {'role_id': v}), done: 'Rôle modifié.');
                    }
                  },
                ),
              ),
            _Section(
              title: 'Interdictions de module',
              child: Column(
                children: [
                  for (final m in const {'forum': 'Forum', 'games': 'Jeux', 'messages': 'Messagerie'}.entries)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(m.value),
                      value: bans.contains(m.key),
                      onChanged: (ban) async {
                        final reason = ban ? await promptText(context, title: 'Motif', action: 'Interdire') : null;
                        if (ban && reason == null) return;
                        await a.run(
                          (api) => api.post('/membres/$id/module', {'module': m.key, 'action': ban ? 'ban' : 'unban', 'reason': reason}),
                        );
                      },
                    ),
                ],
              ),
            ),
            _Section(
              title: 'Avertissements en cours',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (listOf(d['warnings_active']).isEmpty) const Text('Aucun.', style: TextStyle(color: VeldraColors.textMuted)),
                  for (final w in listOf(d['warnings_active'])) Text('• Niveau ${w['level']} : ${str(w['reason'])}'),
                ],
              ),
            ),
            _Section(
              title: 'Notes du staff',
              trailing: TextButton.icon(
                onPressed: () async {
                  final note = await promptText(context, title: 'Ajouter une note', action: 'Ajouter');
                  if (note != null) await a.run((api) => api.post('/membres/$id/notes', {'note': note}));
                },
                icon: const Icon(Icons.add),
                label: const Text('Note'),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (listOf(d['notes']).isEmpty) const Text('Aucune.', style: TextStyle(color: VeldraColors.textMuted)),
                  for (final n in listOf(d['notes']))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(str(n['content'] ?? n['note'])),
                      subtitle: Text('${str(n['author_name'])} · ${shortDateTime(str(n['created_at']))}'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'La suppression définitive d’un compte se fait uniquement depuis le site.',
              style: TextStyle(color: VeldraColors.textMuted, fontSize: 12),
            ),
          ],
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                ?trailing,
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}
