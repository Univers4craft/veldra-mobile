import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/content_api.dart';
import '../api/content_models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/format.dart';

/// Boîte de réception : échanges privés et groupes.
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  ({List<Conversation> direct, List<Conversation> group, int unread})? _inbox;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final inbox = await context.read<ContentApi>().inbox();
      if (mounted) {
        setState(() {
          _inbox = inbox;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _open(Conversation c) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationScreen(id: c.id, title: c.subject.isEmpty ? c.partners : c.subject),
      ),
    );
    _load();
  }

  Future<void> _compose() async {
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(builder: (_) => const NewMessageScreen()));
    await _load();
    if (id != null && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ConversationScreen(id: id, title: 'Conversation'),
        ),
      );
      _load();
    }
  }

  Widget _list(List<Conversation> items, String empty) {
    if (items.isEmpty) return EmptyState(icon: Icons.mail_outline, text: empty);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        itemCount: items.length,
        separatorBuilder: (_, _) => const Divider(height: 1, color: VeldraColors.border),
        itemBuilder: (_, i) {
          final c = items[i];
          return ListTile(
            onTap: () => _open(c),
            leading: CircleAvatar(
              backgroundColor: VeldraColors.surfaceRaised,
              child: Icon(c.group ? Icons.groups : Icons.person, color: VeldraColors.primary),
            ),
            title: Text(
              c.subject.isEmpty ? c.partners : c.subject,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: c.unread > 0 ? FontWeight.w700 : FontWeight.w400),
            ),
            subtitle: Text('${c.partners} · ${c.preview}', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(shortDate(c.lastMessageAt), style: const TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
                if (c.unread > 0) ...[const SizedBox(height: 4), Badge(label: Text('${c.unread}'), backgroundColor: VeldraColors.primary)],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inbox = _inbox;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Messages'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Privés'),
              Tab(text: 'Groupes'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(tooltip: 'Nouveau message', onPressed: _compose, child: const Icon(Icons.edit)),
        body: inbox == null
            ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
            : TabBarView(children: [_list(inbox.direct, 'Aucune conversation privée.'), _list(inbox.group, 'Aucun groupe.')]),
      ),
    );
  }
}

/// Un fil de messages privés.
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key, required this.id, required this.title});
  final int id;
  final String title;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  MessageThread? _thread;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({int? page}) async {
    try {
      final t = await context.read<ContentApi>().thread(widget.id, page: page);
      if (mounted) {
        setState(() {
          _thread = t;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<bool> _reply(String text) async {
    try {
      await context.read<ContentApi>().reply(widget.id, text);
      await _load();
      return true;
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _thread;
    return Scaffold(
      appBar: AppBar(title: Text(t?.title ?? widget.title, overflow: TextOverflow.ellipsis)),
      body: t == null
          ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (t.messages.page > 1)
                  TextButton(
                    onPressed: () => _load(page: t.messages.page - 1),
                    child: const Text('Messages précédents'),
                  ),
                for (final m in t.messages.items) _bubble(m),
                if (t.messages.page < t.messages.pages)
                  TextButton(
                    onPressed: () => _load(page: t.messages.page + 1),
                    child: const Text('Messages suivants'),
                  ),
              ],
            ),
      bottomNavigationBar: t == null ? null : ReplyBar(hint: 'Votre réponse…', onSend: _reply),
    );
  }

  Widget _bubble(PrivateMessage m) {
    if (m.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(child: SiteHtml(m.html)),
      );
    }
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: m.mine ? VeldraColors.primary.withValues(alpha: 0.22) : VeldraColors.surfaceRaised,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!m.mine)
              Text(
                m.author,
                style: const TextStyle(fontWeight: FontWeight.w600, color: VeldraColors.accent),
              ),
            SiteHtml(m.html),
            const SizedBox(height: 4),
            Text(shortDateTime(m.createdAt), style: const TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
          ],
        ),
      ),
    );
  }
}

/// Nouveau message : un pseudo (échange privé) ou plusieurs (groupe).
class NewMessageScreen extends StatefulWidget {
  const NewMessageScreen({super.key, this.recipient = ''});
  final String recipient;

  @override
  State<NewMessageScreen> createState() => _NewMessageScreenState();
}

class _NewMessageScreenState extends State<NewMessageScreen> {
  late final _to = TextEditingController(text: widget.recipient);
  final _subject = TextEditingController();
  final _content = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _to.dispose();
    _subject.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      final id = await context.read<ContentApi>().startConversation(_to.text, _subject.text, _content.text);
      if (mounted) Navigator.of(context).pop(id);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouveau message')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _to,
            decoration: const InputDecoration(
              labelText: 'Destinataire(s)',
              helperText: 'Plusieurs pseudos séparés par des virgules créent un groupe.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subject,
            maxLength: 190,
            decoration: const InputDecoration(labelText: 'Sujet (facultatif)', counterText: ''),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _content,
            minLines: 6,
            maxLines: 14,
            decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _send,
            icon: const Icon(Icons.send),
            label: const Text('Envoyer'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ],
      ),
    );
  }
}
