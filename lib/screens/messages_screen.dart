import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../notifications/notification_checker.dart';
import '../api/api_exception.dart';
import '../api/content_api.dart';
import '../api/content_models.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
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
  bool _archives = false;

  /// Conversation ouverte dans le volet de droite, sur grand écran.
  Conversation? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final inbox = await context.read<ContentApi>().inbox(archived: _archives);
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
    if (Adaptive.isExpanded(context)) {
      setState(() => _selected = c);
      return;
    }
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
        separatorBuilder: (_, _) => Divider(height: 1, color: VeldraColors.border),
        itemBuilder: (_, i) {
          final c = items[i];
          return ListTile(
            selected: _selected?.id == c.id && Adaptive.isExpanded(context),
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
                Text(shortDate(c.lastMessageAt), style: TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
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
    final inbox = _inboxView(context);
    if (!Adaptive.isExpanded(context)) return inbox;
    final c = _selected;
    return TwoPane(
      firstWidth: 380,
      first: inbox,
      second: c == null
          ? const Scaffold(
              body: EmptyState(icon: Icons.forum_outlined, text: 'Choisissez une conversation.'),
            )
          : ConversationScreen(
              key: ValueKey(c.id),
              id: c.id,
              title: c.subject.isEmpty ? c.partners : c.subject,
              onClose: () {
                setState(() => _selected = null);
                _load();
              },
            ),
    );
  }

  Widget _inboxView(BuildContext context) {
    final inbox = _inbox;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_archives ? 'Archives' : 'Messages'),
          actions: [
            IconButton(
              tooltip: 'Rechercher',
              icon: const Icon(Icons.search),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MessageSearchScreen())),
            ),
            IconButton(
              tooltip: _archives ? 'Boîte de réception' : 'Archives',
              icon: Icon(_archives ? Icons.inbox_outlined : Icons.archive_outlined),
              onPressed: () {
                setState(() {
                  _archives = !_archives;
                  _inbox = null;
                });
                _load();
              },
            ),
          ],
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
  const ConversationScreen({super.key, required this.id, required this.title, this.onClose});
  final int id;
  final String title;

  /// En volet (grand écran) : fermer le fil revient à le désélectionner,
  /// pas à quitter la messagerie.
  final VoidCallback? onClose;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  MessageThread? _thread;
  String? _error;

  @override
  void initState() {
    super.initState();
    NotificationChecker.dismissFor('/messages/${widget.id}');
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
      appBar: AppBar(
        title: Text(t?.title ?? widget.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (t != null)
            PopupMenuButton<String>(
              tooltip: 'Conversation',
              onSelected: _conversationAction,
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'epingler', child: Text('Épingler')),
                const PopupMenuItem(value: 'desepingler', child: Text('Désépingler')),
                const PopupMenuItem(value: 'non-lu', child: Text('Marquer comme non lu')),
                PopupMenuItem(value: t.archived ? 'desarchiver' : 'archiver', child: Text(t.archived ? 'Désarchiver' : 'Archiver')),
                if (t.group) const PopupMenuItem(value: 'membres', child: Text('Membres du groupe')),
                if (t.group && t.owner) const PopupMenuItem(value: 'renommer', child: Text('Renommer le groupe')),
                if (t.group) const PopupMenuItem(value: 'quitter', child: Text('Quitter le groupe')),
              ],
            ),
        ],
      ),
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
      bottomNavigationBar: t == null ? null : ReplyBar(key: _replyKey, hint: 'Votre réponse…', onSend: _reply),
    );
  }

  ContentApi get _api => context.read<ContentApi>();

  Future<void> _run(Future<void> Function() action, {String? done, bool close = false}) async {
    try {
      await action();
      if (!mounted) return;
      if (done != null) toast(context, done);
      if (close) {
        if (widget.onClose != null) {
          widget.onClose!();
        } else {
          Navigator.of(context).pop();
        }
      } else {
        await _load();
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _conversationAction(String action) async {
    final t = _thread;
    if (t == null) return;
    switch (action) {
      case 'epingler':
        await _run(() => _api.conversationAction(t.id, 'epingler'), done: 'Conversation épinglée.');
      case 'desepingler':
        await _run(() => _api.conversationAction(t.id, 'epingler', {'etat': 'off'}), done: 'Conversation désépinglée.');
      case 'non-lu':
        await _run(() => _api.conversationAction(t.id, 'non-lu'), done: 'Marquée comme non lue.', close: true);
      case 'archiver' || 'desarchiver':
        await _run(() => _api.conversationAction(t.id, action), done: action == 'archiver' ? 'Archivée.' : 'Désarchivée.', close: true);
      case 'quitter':
        if (await confirmAction(context, title: 'Quitter ce groupe ?', action: 'Quitter')) {
          await _run(() => _api.conversationAction(t.id, 'quitter'), done: 'Vous avez quitté le groupe.', close: true);
        }
      case 'renommer':
        final name = await promptText(context, title: 'Nom du groupe', initial: t.title, action: 'Renommer', maxLines: 1);
        if (name != null) await _run(() => _api.conversationAction(t.id, 'renommer', {'subject': name}));
      case 'membres':
        await _members(t);
    }
  }

  Future<void> _members(MessageThread t) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final p in t.participants)
              ListTile(
                leading: Icon(p.owner ? Icons.star : Icons.person_outline),
                title: Text(p.username),
                subtitle: p.owner ? const Text('Propriétaire') : null,
                trailing: t.owner && !p.owner
                    ? PopupMenuButton<String>(
                        onSelected: (a) {
                          Navigator.pop(sheet);
                          _run(
                            () => _api.conversationAction(t.id, a, {'user_id': p.id}),
                            done: a == 'retirer' ? '${p.username} a été retiré.' : 'Groupe transféré à ${p.username}.',
                          );
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'retirer', child: Text('Retirer du groupe')),
                          PopupMenuItem(value: 'transferer', child: Text('Lui confier le groupe')),
                        ],
                      )
                    : null,
              ),
            if (t.owner)
              ListTile(
                leading: const Icon(Icons.person_add_alt),
                title: const Text('Ajouter un membre'),
                onTap: () async {
                  Navigator.pop(sheet);
                  final name = await promptText(context, title: 'Pseudo à ajouter', action: 'Ajouter', maxLines: 1);
                  if (name != null) await _run(() => _api.conversationAction(t.id, 'ajouter', {'username': name}));
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _messageActions(PrivateMessage m) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.copy), title: const Text('Copier'), onTap: () => Navigator.pop(sheet, 'copy')),
            ListTile(leading: const Icon(Icons.format_quote), title: const Text('Citer'), onTap: () => Navigator.pop(sheet, 'quote')),
            if (m.canEdit)
              ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Modifier'), onTap: () => Navigator.pop(sheet, 'edit')),
            if (!m.mine)
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Signaler'),
                onTap: () => Navigator.pop(sheet, 'report'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.content));
        if (mounted) toast(context, 'Message copié.');
      case 'quote':
        _replyKey.currentState?.insert('> ${m.author} a écrit :\n> ${m.content.replaceAll('\n', '\n> ')}\n\n');
      case 'edit':
        final text = await promptText(context, title: 'Modifier le message', initial: m.content, action: 'Enregistrer', maxLines: 10);
        if (text != null) await _run(() => _api.editPrivateMessage(widget.id, m.id, text), done: 'Message modifié.');
      case 'report':
        await reportContent(context, _api.reportReasons, (reason, details) => _api.report('message', m.id, reason, details));
    }
  }

  final _replyKey = GlobalKey<ReplyBarState>();

  Widget _bubble(PrivateMessage m) {
    if (m.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(child: SiteHtml(m.html)),
      );
    }
    return Align(
      alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _messageActions(m),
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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    [shortDateTime(m.createdAt), if (m.edited) 'modifié', if (m.mine && m.read) 'lu'].join(' · '),
                    style: TextStyle(fontSize: 11, color: VeldraColors.textMuted),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => _messageActions(m),
                    child: Icon(Icons.more_horiz, size: 18, color: VeldraColors.textMuted),
                  ),
                ],
              ),
            ],
          ),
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

/// Recherche dans ses messages privés.
class MessageSearchScreen extends StatefulWidget {
  const MessageSearchScreen({super.key});

  @override
  State<MessageSearchScreen> createState() => _MessageSearchScreenState();
}

class _MessageSearchScreenState extends State<MessageSearchScreen> {
  List<Map<String, dynamic>>? _items;
  bool _busy = false;

  Future<void> _search(String q) async {
    if (q.trim().length < 2) return;
    setState(() => _busy = true);
    try {
      final items = await context.read<ContentApi>().searchMessages(q.trim());
      if (mounted) setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(hintText: 'Rechercher dans mes messages…', isDense: true),
          onSubmitted: _search,
        ),
      ),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : items == null
          ? const EmptyState(icon: Icons.search, text: 'Tapez au moins deux lettres.')
          : items.isEmpty
          ? const EmptyState(icon: Icons.search_off, text: 'Aucun message trouvé.')
          : ListView(
              children: [
                for (final m in items)
                  ListTile(
                    leading: const Icon(Icons.mail_outline),
                    title: Text((m['subject'] ?? '').toString().isEmpty ? (m['author'] ?? '').toString() : m['subject'].toString()),
                    subtitle: Text('${m['author']} · ${m['preview']}', maxLines: 2, overflow: TextOverflow.ellipsis),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ConversationScreen(id: (m['conversation_id'] as num).toInt(), title: (m['subject'] ?? '').toString()),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
