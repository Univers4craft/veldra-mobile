import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/admin_api.dart';
import '../../api/api_exception.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/format.dart';
import 'admin_page.dart';

/// Chat du staff (messages chiffrés côté serveur, comme sur le site).
class AdminStaffChatScreen extends StatefulWidget {
  const AdminStaffChatScreen({super.key});

  @override
  State<AdminStaffChatScreen> createState() => _AdminStaffChatScreenState();
}

class _AdminStaffChatScreenState extends State<AdminStaffChatScreen> {
  final List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _online = [];
  int _me = 0;
  bool _canDeleteAny = false;
  Timer? _timer;
  String? _error;

  AdminApi get _api => context.read<AdminApi>();

  @override
  void initState() {
    super.initState();
    _poll(initial: true);
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _poll({bool initial = false}) async {
    final after = _messages.isEmpty ? 0 : (_messages.map((m) => (m['id'] as num).toInt()).reduce((a, b) => a > b ? a : b));
    try {
      final data = await adminCall(context, _api, () => _api.get('/chat', query: {if (!initial && after > 0) 'after': '$after'}));
      if (data == null) {
        if (mounted && initial) Navigator.of(context).maybePop();
        return;
      }
      if (!mounted) return;
      setState(() {
        final nouveaux = listOf(data['messages']);
        if (initial) _messages.clear();
        final known = _messages.map((m) => m['id']).toSet();
        _messages.addAll(nouveaux.where((m) => !known.contains(m['id'])));
        _messages.sort((a, b) => (a['id'] as num).compareTo(b['id'] as num));
        _online = listOf(data['online']);
        _me = (data['me'] as num?)?.toInt() ?? 0;
        _canDeleteAny = data['can_delete_any'] == true;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<bool> _send(String text) async {
    try {
      await adminCall(context, _api, () => _api.post('/chat', {'content': text}));
      await _poll();
      return true;
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
      return false;
    }
  }

  Future<void> _delete(Map<String, dynamic> m) async {
    if (!await confirmAction(context, title: 'Retirer ce message ?', action: 'Retirer')) return;
    if (!mounted) return;
    try {
      await adminCall(context, _api, () => _api.post('/chat/${m['id']}/supprimer'));
      setState(() => _messages.removeWhere((x) => x['id'] == m['id']));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat du staff'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              _online.isEmpty ? '' : 'En ligne : ${_online.map((u) => str(u['username'])).join(', ')}',
              style: const TextStyle(color: VeldraColors.textMuted, fontSize: 12),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (_error != null)
            MaterialBanner(
              content: Text(_error!),
              actions: [TextButton(onPressed: _poll, child: const Text('Réessayer'))],
            ),
          Expanded(
            child: ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (_, i) {
                final m = _messages[_messages.length - 1 - i];
                final mine = (m['author_id'] as num?)?.toInt() == _me;
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: GestureDetector(
                    onLongPress: mine || _canDeleteAny ? () => _delete(m) : null,
                    child: Container(
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: mine ? VeldraColors.accent.withValues(alpha: 0.2) : VeldraColors.surfaceRaised,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!mine)
                            Text(
                              str(m['author_name']),
                              style: const TextStyle(fontWeight: FontWeight.w600, color: VeldraColors.accent),
                            ),
                          SelectableText(str(m['content'])),
                          Text(shortDateTime(str(m['created_at'])), style: const TextStyle(fontSize: 10, color: VeldraColors.textMuted)),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          ReplyBar(hint: 'Message au staff…', onSend: _send, maxLength: 4000),
        ],
      ),
    );
  }
}

/// Annonces du site.
class AdminAnnouncementsScreen extends StatelessWidget {
  const AdminAnnouncementsScreen({super.key});

  Future<void> _publish(BuildContext context, AdminActions a) async {
    final title = TextEditingController();
    final content = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nouvelle annonce'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Titre'),
              ),
              TextField(
                controller: content,
                minLines: 5,
                maxLines: 10,
                decoration: const InputDecoration(labelText: 'Contenu (Markdown)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Publier')),
        ],
      ),
    );
    if (ok == true) {
      await a.run((api) => api.post('/annonces', {'title': title.text.trim(), 'content': content.text.trim()}), done: 'Annonce publiée.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Annonces',
      load: (api) => api.get('/annonces'),
      floating: (context, a) => FloatingActionButton(onPressed: () => _publish(context, a), child: const Icon(Icons.add)),
      builder: (context, data, a) {
        final items = listOf(data['items']);
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (items.isEmpty)
              const SizedBox(
                height: 300,
                child: EmptyState(icon: Icons.campaign_outlined, text: 'Aucune annonce.'),
              ),
            for (final n in items)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(str(n['title']), style: const TextStyle(fontWeight: FontWeight.w700)),
                          ),
                          if (n['is_active'] == 0 || n['is_active'] == false) const Pill('Masquée', color: VeldraColors.textMuted),
                        ],
                      ),
                      Text(
                        '${str(n['author_name'])} · ${shortDate(str(n['created_at']))}',
                        style: const TextStyle(color: VeldraColors.textMuted, fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      SiteHtml(str(n['content_rendered'])),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () {
                              final active = !(n['is_active'] == 0 || n['is_active'] == false);
                              a.run((api) => api.post('/annonces/${n['id']}/basculer', {'action': active ? 'hide' : 'activate'}));
                            },
                            child: Text(n['is_active'] == 0 || n['is_active'] == false ? 'Réactiver' : 'Masquer'),
                          ),
                          TextButton(
                            onPressed: () async {
                              if (await confirmAction(context, title: 'Supprimer cette annonce ?', action: 'Supprimer')) {
                                await a.run((api) => api.post('/annonces/${n['id']}/supprimer'), done: 'Annonce supprimée.');
                              }
                            },
                            child: const Text('Supprimer', style: TextStyle(color: VeldraColors.danger)),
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

/// Paramètres du site, par groupe.
class AdminSettingsScreen extends StatelessWidget {
  const AdminSettingsScreen({super.key});

  Future<void> _edit(BuildContext context, AdminActions a, Map<String, dynamic> s) async {
    final key = str(s['key']);
    String? value;
    if (s['type'] == 'boolean') {
      value = str(s['value']) == '1' ? '0' : '1';
      if (!await confirmAction(context, title: value == '1' ? 'Activer ?' : 'Désactiver ?', message: str(s['description']))) return;
    } else {
      if (!context.mounted) return;
      value = await promptText(
        context,
        title: str(s['description']).isEmpty ? key : str(s['description']),
        initial: str(s['value']),
        action: 'Enregistrer',
        maxLines: 3,
      );
      if (value == null) return;
    }
    await a.run(
      (api) => api.post('/parametres', {
        'reglages': {key: value},
      }),
      done: 'Paramètre enregistré.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Paramètres du site',
      load: (api) => api.get('/parametres'),
      builder: (context, data, a) {
        final groups = Map<String, dynamic>.from((data['groups'] as Map?) ?? const {});
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final g in groups.entries)
              Card(
                child: ExpansionTile(
                  title: Text(g.key),
                  children: [
                    for (final s in listOf(g.value))
                      ListTile(
                        title: Text(str(s['description']).isEmpty ? str(s['key']) : str(s['description'])),
                        subtitle: Text(str(s['key']), style: const TextStyle(fontSize: 11)),
                        trailing: s['type'] == 'boolean'
                            ? Switch(value: str(s['value']) == '1', onChanged: (_) => _edit(context, a, s))
                            : ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 110),
                                child: Text(str(s['value']), overflow: TextOverflow.ellipsis, textAlign: TextAlign.end),
                              ),
                        onTap: s['type'] == 'boolean' ? null : () => _edit(context, a, s),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
