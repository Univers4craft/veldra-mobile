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
import '../widgets/paged_list.dart';

/// Forum : catégories et forums.
class ForumScreen extends StatefulWidget {
  const ForumScreen({super.key});

  @override
  State<ForumScreen> createState() => _ForumScreenState();
}

class _ForumScreenState extends State<ForumScreen> {
  List<ForumCategory>? _categories;
  String? _error;

  @override
  void initState() {
    super.initState();
    _categories = context.read<ContentApi>().cachedForum()?.categories;
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<ContentApi>().forum();
      if (mounted) {
        setState(() {
          _categories = data.categories;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = _categories;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Forum'),
        actions: [
          IconButton(
            tooltip: 'Rechercher',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ForumSearchScreen())),
          ),
        ],
      ),
      body: ReadableWidth(
        child: cats == null
            ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    for (final c in cats) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
                        child: Text(
                          c.name.toUpperCase(),
                          style: TextStyle(color: VeldraColors.textMuted, fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w700),
                        ),
                      ),
                      for (final f in c.forums)
                        Card(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            onTap: () async {
                              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ForumTopicsScreen(forum: f)));
                              _load();
                            },
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                ),
                                if (f.unread > 0) Badge(label: Text('${f.unread}'), backgroundColor: VeldraColors.primary),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (f.description.isNotEmpty) Text(f.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 4),
                                Text(
                                  '${f.topicCount} sujets · ${f.postCount} messages'
                                  '${f.lastTopicTitle != null ? ' · dernier : ${f.lastTopicTitle}' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: VeldraColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

/// Sujets d'un forum.
class ForumTopicsScreen extends StatefulWidget {
  const ForumTopicsScreen({super.key, required this.forum});
  final ForumSummary forum;

  @override
  State<ForumTopicsScreen> createState() => _ForumTopicsScreenState();
}

class _ForumTopicsScreenState extends State<ForumTopicsScreen> {
  final _list = GlobalKey<PagedListState<TopicSummary>>();
  bool _canCreate = false;

  Future<void> _newTopic() async {
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(builder: (_) => NewTopicScreen(forum: widget.forum)));
    _list.currentState?.refresh();
    if (id != null && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TopicScreen(id: id, title: ''),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<ContentApi>();
    return Scaffold(
      appBar: AppBar(title: Text(widget.forum.name)),
      floatingActionButton: _canCreate
          ? FloatingActionButton.extended(onPressed: _newTopic, icon: const Icon(Icons.add), label: const Text('Nouveau sujet'))
          : null,
      body: PagedList<TopicSummary>(
        columnWidth: double.infinity,
        key: _list,
        load: (page) async {
          final data = await api.forumTopics(widget.forum.slug, page: page);
          if (mounted && data.canCreate != _canCreate) setState(() => _canCreate = data.canCreate);
          return data.topics;
        },
        emptyIcon: Icons.forum_outlined,
        emptyText: 'Aucun sujet dans ce forum.',
        itemBuilder: (context, t) => Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TopicScreen(id: t.id, title: t.title),
                ),
              );
              _list.currentState?.refresh();
            },
            leading: Icon(
              t.locked ? Icons.lock_outline : (t.pinned ? Icons.push_pin_outlined : Icons.chat_bubble_outline),
              color: t.unread ? VeldraColors.primary : VeldraColors.textMuted,
            ),
            title: Text(t.title, style: TextStyle(fontWeight: t.unread ? FontWeight.w700 : FontWeight.w500)),
            subtitle: Text(
              '${t.author} · ${t.postCount} message${t.postCount > 1 ? 's' : ''} · ${shortDate(t.lastPostAt)}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un sujet : messages, « j'aime », réponse.
class TopicScreen extends StatefulWidget {
  const TopicScreen({super.key, required this.id, required this.title});
  final int id;
  final String title;

  @override
  State<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends State<TopicScreen> {
  ForumTopic? _topic;
  String? _error;
  final _scroll = ScrollController();

  ContentApi get _api => context.read<ContentApi>();

  @override
  void initState() {
    super.initState();
    NotificationChecker.dismissFor('/forum/sujets/${widget.id}');
    _load(page: 1);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({required int page}) async {
    try {
      final t = await _api.topic(widget.id, page: page);
      if (!mounted) return;
      setState(() {
        _topic = t;
        _error = null;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<bool> _reply(String text) async {
    try {
      await _api.replyTopic(widget.id, text);
      await _load(page: 0);
      if (_scroll.hasClients) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
      return true;
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
      return false;
    }
  }

  static const _reactionLabels = {'like': 'J’aime', 'helpful': 'Utile', 'thanks': 'Merci'};
  static const _reactionIcons = {'like': Icons.star_outline, 'helpful': Icons.lightbulb_outline, 'thanks': Icons.card_giftcard};

  Widget _tool(String label, IconData icon, VoidCallback onTap, {bool danger = false}) => TextButton.icon(
    onPressed: onTap,
    style: TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      foregroundColor: danger ? VeldraColors.danger : VeldraColors.textMuted,
    ),
    icon: Icon(icon, size: 16),
    label: Text(label, style: const TextStyle(fontSize: 12)),
  );

  Future<void> _react(ForumPost p, String type) async {
    try {
      final r = await _api.reactPost(widget.id, p.id, type);
      if (!mounted) return;
      setState(() {
        p.reactions = {
          for (final k in _reactionLabels.keys) k: (count: r.counts[k] ?? 0, mine: k == type ? r.mine : (p.reactions[k]?.mine ?? false)),
        };
      });
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  void _replyTo(ForumPost p) => _replyKey.currentState?.insert('@${p.author} ');

  Future<void> _reportPost(ForumPost p) =>
      reportContent(context, _api.reportReasons, (reason, details) => _api.report('forum_post', p.id, reason, details));

  int get _page => _topic?.posts.page ?? 1;

  Future<void> _run(Future<void> Function() action, {String? done, int? page}) async {
    try {
      await action();
      await _load(page: page ?? _page);
      if (done != null && mounted) toast(context, done);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _subscribe() => _run(() => _api.toggleSubscribe(widget.id));

  Future<void> _moderate(String action) async {
    final t = _topic;
    if (t == null) return;
    switch (action) {
      case 'pin':
        await _run(() => _api.pinTopic(t.id));
      case 'lock':
        await _run(() => _api.lockTopic(t.id));
      case 'move':
        final target = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder: (sheet) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final m in t.moveTargets)
                  ListTile(title: Text(m.name), subtitle: Text(m.category), onTap: () => Navigator.pop(sheet, m.slug)),
              ],
            ),
          ),
        );
        if (target != null) await _run(() => _api.moveTopic(t.id, target), done: 'Sujet déplacé.');
      case 'delete':
        if (await confirmAction(
          context,
          title: 'Supprimer ce sujet ?',
          message: 'Tous ses messages seront supprimés.',
          action: 'Supprimer',
        )) {
          try {
            await _api.deleteTopic(t.id);
            if (mounted) Navigator.of(context).pop();
          } on ApiException catch (e) {
            if (mounted) toast(context, e.message);
          }
        }
    }
  }

  final _replyKey = GlobalKey<ReplyBarState>();

  Future<void> _postAction(ForumPost p, String action) async {
    switch (action) {
      case 'edit':
        final text = await promptText(context, title: 'Modifier le message', initial: p.content ?? '', action: 'Enregistrer', maxLines: 12);
        if (text != null) await _run(() => _api.editPost(widget.id, p.id, text), done: 'Message modifié.');
      case 'solution':
        await _run(() => _api.toggleSolution(widget.id, p.id));
      case 'delete':
        if (await confirmAction(context, title: 'Supprimer ce message ?', action: 'Supprimer')) {
          await _run(() => _api.deletePost(widget.id, p.id), done: 'Message supprimé.');
        }
      case 'quote':
        _replyKey.currentState?.insert('> ${p.author} a écrit :\n> ${_plain(p.html).replaceAll('\n', '\n> ')}\n\n');
    }
  }

  String _plain(String html) => html
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .trim();

  Color _roleColor(String hex) {
    final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return v == null ? VeldraColors.textMuted : Color(0xFF000000 | v);
  }

  @override
  Widget build(BuildContext context) {
    final t = _topic;
    return Scaffold(
      appBar: AppBar(
        title: Text(t?.title ?? widget.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (t != null && t.canReply)
            IconButton(
              tooltip: t.subscribed ? 'Ne plus suivre' : 'Suivre ce sujet',
              icon: Icon(t.subscribed ? Icons.notifications_active : Icons.notifications_none),
              onPressed: _subscribe,
            ),
          if (t != null && t.canModerate)
            PopupMenuButton<String>(
              tooltip: 'Modération',
              icon: const Icon(Icons.shield_outlined),
              onSelected: _moderate,
              itemBuilder: (_) => [
                PopupMenuItem(value: 'pin', child: Text(t.pinned ? 'Désépingler' : 'Épingler')),
                PopupMenuItem(value: 'lock', child: Text(t.locked ? 'Déverrouiller' : 'Verrouiller')),
                const PopupMenuItem(value: 'move', child: Text('Déplacer…')),
                const PopupMenuItem(value: 'delete', child: Text('Supprimer le sujet')),
              ],
            ),
        ],
      ),
      body: ReadableWidth(
        child: t == null
            ? (_error != null
                  ? ErrorState(message: _error!, onRetry: () => _load(page: 1))
                  : const Center(child: CircularProgressIndicator()))
            : ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(12),
                children: [
                  for (final p in t.posts.items)
                    Card(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (p.solution)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 6),
                                child: Pill('✓ Meilleure réponse', color: VeldraColors.success),
                              ),
                            Row(
                              children: [
                                Text(p.author, style: const TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(width: 8),
                                if (p.role.isNotEmpty) Pill(p.role, color: _roleColor(p.roleColor)),
                                const Spacer(),
                                Text(shortDateTime(p.createdAt), style: TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SiteHtml(p.html),
                            if (p.edited) Text('modifié', style: TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
                            const SizedBox(height: 6),
                            // Réactions, comme sous chaque message du site.
                            p.own
                                ? Text(
                                    '${p.reactions.values.fold<int>(0, (a, r) => a + r.count)} réaction(s)',
                                    style: TextStyle(fontSize: 12, color: VeldraColors.textMuted),
                                  )
                                : Wrap(
                                    spacing: 6,
                                    children: [
                                      for (final e in _reactionLabels.entries)
                                        FilterChip(
                                          visualDensity: VisualDensity.compact,
                                          avatar: Icon(_reactionIcons[e.key], size: 16),
                                          label: Text('${e.value} ${p.reactions[e.key]?.count ?? 0}'),
                                          selected: p.reactions[e.key]?.mine ?? false,
                                          onSelected: t.canReply ? (_) => _react(p, e.key) : null,
                                        ),
                                    ],
                                  ),
                            // Outils du message, visibles comme sur le site.
                            Wrap(
                              spacing: 0,
                              children: [
                                if (t.canReply && !p.own) _tool('Répondre', Icons.reply, () => _replyTo(p)),
                                if (t.canReply) _tool('Citer', Icons.format_quote, () => _postAction(p, 'quote')),
                                if (!p.first && t.canMarkSolution)
                                  _tool(
                                    p.solution ? 'Retirer la solution' : 'Marquer comme solution',
                                    Icons.check_circle_outline,
                                    () => _postAction(p, 'solution'),
                                  ),
                                if (!p.own) _tool('Signaler', Icons.flag_outlined, () => _reportPost(p)),
                                if (p.canEdit && p.content != null) _tool('Modifier', Icons.edit_outlined, () => _postAction(p, 'edit')),
                                if (p.canDelete) _tool('Supprimer', Icons.delete_outline, () => _postAction(p, 'delete'), danger: true),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (t.posts.pages > 1)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: t.posts.page > 1 ? () => _load(page: t.posts.page - 1) : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Text('Page ${t.posts.page} / ${t.posts.pages}'),
                        IconButton(
                          onPressed: t.posts.page < t.posts.pages ? () => _load(page: t.posts.page + 1) : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  if (t.locked)
                    Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Ce sujet est verrouillé.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: VeldraColors.textMuted),
                      ),
                    ),
                ],
              ),
      ),
      bottomNavigationBar: t != null && t.canReply ? ReplyBar(key: _replyKey, hint: 'Votre réponse…', onSend: _reply) : null,
    );
  }
}

class NewTopicScreen extends StatefulWidget {
  const NewTopicScreen({super.key, required this.forum});
  final ForumSummary forum;

  @override
  State<NewTopicScreen> createState() => _NewTopicScreenState();
}

class _NewTopicScreenState extends State<NewTopicScreen> {
  final _title = TextEditingController();
  final _content = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    setState(() => _busy = true);
    try {
      final id = await context.read<ContentApi>().createTopic(widget.forum.slug, _title.text, _content.text);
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
      appBar: AppBar(title: Text('Nouveau sujet · ${widget.forum.name}', overflow: TextOverflow.ellipsis)),
      body: ReadableWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _title,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Titre'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _content,
              minLines: 8,
              maxLines: 20,
              decoration: const InputDecoration(
                labelText: 'Message',
                helperText: 'Markdown accepté, comme sur le site.',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _publish,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: const Text('Publier'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Recherche dans les sujets du forum.
class ForumSearchScreen extends StatefulWidget {
  const ForumSearchScreen({super.key});

  @override
  State<ForumSearchScreen> createState() => _ForumSearchScreenState();
}

class _ForumSearchScreenState extends State<ForumSearchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final api = context.read<ContentApi>();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(hintText: 'Rechercher dans le forum…', isDense: true),
          onSubmitted: (v) => setState(() => _query = v.trim()),
        ),
      ),
      body: _query.length < 2
          ? const EmptyState(icon: Icons.search, text: 'Tapez au moins deux lettres.')
          : PagedList<TopicSummary>(
              columnWidth: double.infinity,
              key: ValueKey(_query),
              load: (page) => api.searchForum(_query, page: page),
              emptyIcon: Icons.search_off,
              emptyText: 'Aucun sujet trouvé.',
              itemBuilder: (context, t) => Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  title: Text(t.title),
                  subtitle: Text('${t.author} · ${t.postCount} message${t.postCount > 1 ? 's' : ''}'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TopicScreen(id: t.id, title: t.title),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
