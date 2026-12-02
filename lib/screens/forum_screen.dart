import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/content_api.dart';
import '../api/content_models.dart';
import '../theme.dart';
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
      appBar: AppBar(title: const Text('Forum')),
      body: cats == null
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
                        style: const TextStyle(
                          color: VeldraColors.textMuted,
                          fontSize: 12,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w700,
                        ),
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
                                style: const TextStyle(fontSize: 12, color: VeldraColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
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

  Future<void> _like(ForumPost p) async {
    try {
      final r = await _api.like(widget.id, p.id);
      if (mounted) {
        setState(() {
          p.liked = r.liked;
          p.likes = r.likes;
        });
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Color _roleColor(String hex) {
    final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return v == null ? VeldraColors.textMuted : Color(0xFF000000 | v);
  }

  @override
  Widget build(BuildContext context) {
    final t = _topic;
    return Scaffold(
      appBar: AppBar(title: Text(t?.title ?? widget.title, overflow: TextOverflow.ellipsis)),
      body: t == null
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
                          Row(
                            children: [
                              Text(p.author, style: const TextStyle(fontWeight: FontWeight.w700)),
                              const SizedBox(width: 8),
                              if (p.role.isNotEmpty) Pill(p.role, color: _roleColor(p.roleColor)),
                              const Spacer(),
                              Text(shortDateTime(p.createdAt), style: const TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SiteHtml(p.html),
                          Row(
                            children: [
                              if (p.edited) const Text('modifié', style: TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: () => _like(p),
                                icon: Icon(
                                  p.liked ? Icons.favorite : Icons.favorite_border,
                                  size: 18,
                                  color: p.liked ? VeldraColors.danger : null,
                                ),
                                label: Text('${p.likes}'),
                              ),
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
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Ce sujet est verrouillé.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: VeldraColors.textMuted),
                    ),
                  ),
              ],
            ),
      bottomNavigationBar: t != null && t.canReply ? ReplyBar(hint: 'Votre réponse…', onSend: _reply) : null,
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
      body: ListView(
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
    );
  }
}
