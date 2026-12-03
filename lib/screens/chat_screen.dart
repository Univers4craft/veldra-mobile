import 'package:flutter/services.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/chat_api.dart';
import '../api/models.dart';
import '../config.dart';
import '../navigation/site_links.dart';
import '../theme.dart';
import '../widgets/chat_bubble.dart';

/// Chat global, section à part entière de l'application.
///
/// Le salon n'est interrogé que lorsque l'onglet est visible et l'application
/// au premier plan : inutile de réveiller le site pour un écran fermé.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.active});

  final bool active;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  ChatInfo? _info;
  String? _channel;
  final List<ChatMessage> _messages = [];
  Map<String, int> _online = {};
  String? _error;
  bool _sending = false;
  bool _loadingOlder = false;
  bool _noOlder = false;
  Timer? _timer;
  bool _foreground = true;
  DateTime _lastActivity = DateTime.now();
  int _loop = 0;

  ChatApi get _api => context.read<ChatApi>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    _input.addListener(_wake);
    _info = _api.cachedInfo();
    chatChannel.addListener(_onChannelRequest);
    _loadInfo();
  }

  @override
  void didUpdateWidget(ChatScreen old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active) _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _schedule();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    chatChannel.removeListener(_onChannelRequest);
    _timer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Temps réel, au rythme du site (une seconde) : chaque vérification
  /// attend la fin de la précédente, et le rythme ralentit quand le salon
  /// est calme depuis une minute, puis repart dès qu'un message arrive.
  void _schedule() {
    _timer?.cancel();
    // Une seule boucle à la fois : une vérification encore en cours d'une
    // boucle précédente (changement de salon) ne relance rien.
    final loop = ++_loop;
    if (!(widget.active && _foreground && _channel != null)) return;
    _poll().whenComplete(() {
      if (!mounted || loop != _loop || !(widget.active && _foreground)) return;
      final calm = DateTime.now().difference(_lastActivity) > const Duration(minutes: 1);
      _timer = Timer(calm ? AppConfig.chatIdlePollInterval : AppConfig.chatPollInterval, _schedule);
    });
  }

  void _wake() {
    final wasCalm = DateTime.now().difference(_lastActivity) > const Duration(minutes: 1);
    _lastActivity = DateTime.now();
    // Sortie du mode calme : on vérifie tout de suite, sans attendre.
    if (wasCalm && _timer?.isActive == true) _schedule();
  }

  /// Salon demandé par une notification de mention, s'il existe.
  String? _requested(ChatInfo info) {
    final slug = chatChannel.value;
    if (slug == null) return null;
    chatChannel.value = null;
    return info.channels.any((c) => c.slug == slug) ? slug : null;
  }

  void _onChannelRequest() {
    final info = _info;
    if (info == null || chatChannel.value == null) return;
    final slug = _requested(info);
    if (slug != null && slug != _channel) _openChannel(slug);
  }

  Future<void> _loadInfo() async {
    try {
      final info = await _api.info();
      if (!mounted) return;
      setState(() {
        _info = info;
        _error = null;
        _channel = _requested(info) ?? _channel ?? (info.channels.isEmpty ? null : info.channels.first.slug);
      });
      await _openChannel(_channel);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _openChannel(String? slug) async {
    if (slug == null) return;
    _wake();
    _loop++;
    _timer?.cancel();
    setState(() {
      _channel = slug;
      _messages.clear();
      _noOlder = false;
    });
    try {
      final page = await _api.messages(slug);
      if (!mounted || _channel != slug) return;
      setState(() {
        _messages.addAll(page.messages);
        _applyReactions(page.reactions);
        _online = page.online;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    _schedule();
  }

  Future<void> _poll() async {
    final slug = _channel;
    if (slug == null) return;
    try {
      final last = _messages.isEmpty ? 0 : _messages.last.id;
      final page = await _api.messages(slug, after: last, visible: _messages.map((m) => m.id).toList());
      if (!mounted || _channel != slug) return;
      setState(() {
        if (_messages.isNotEmpty) {
          _messages.removeWhere((m) => !page.existing.contains(m.id));
        }
        final known = _messages.map((m) => m.id).toSet();
        final fresh = page.messages.where((m) => !known.contains(m.id)).toList();
        if (fresh.isNotEmpty) _wake();
        _messages.addAll(fresh);
        _applyReactions(page.reactions);
        _online = page.online;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted && e.status == 0) setState(() => _error = e.message);
    }
  }

  void _onScroll() {
    // Liste inversée : le haut de l'historique est à l'extrémité max.
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _loadOlder();
  }

  Future<void> _loadOlder() async {
    final slug = _channel;
    if (_loadingOlder || _noOlder || slug == null || _messages.isEmpty) return;
    _loadingOlder = true;
    try {
      final page = await _api.messages(slug, before: _messages.first.id);
      if (!mounted || _channel != slug) return;
      setState(() {
        if (page.messages.isEmpty) _noOlder = true;
        _messages.insertAll(0, page.messages);
        _applyReactions(page.reactions);
      });
    } on ApiException catch (_) {
      // Réessayé au prochain défilement.
    } finally {
      _loadingOlder = false;
    }
  }

  void _applyReactions(Map<int, List<ChatReaction>> reactions) {
    for (final m in _messages) {
      final r = reactions[m.id];
      if (r != null) m.reactions = r;
    }
  }

  Future<void> _send() async {
    _wake();
    final text = _input.text.trim();
    final slug = _channel;
    if (text.isEmpty || slug == null || _sending) return;
    setState(() => _sending = true);
    try {
      final message = await _api.send(slug, text);
      _input.clear();
      if (!mounted) return;
      setState(() {
        if (!_messages.any((m) => m.id == message.id)) _messages.add(message);
      });
      if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _actions(ChatMessage m) async {
    final info = _info;
    if (info == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (info.canPost)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final emoji in info.reactions)
                        IconButton(
                          iconSize: 30,
                          icon: Text(emoji, style: const TextStyle(fontSize: 28)),
                          onPressed: () {
                            Navigator.pop(sheet);
                            _react(m, emoji);
                          },
                        ),
                    ],
                  ),
                ),
              if (m.canDelete)
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Supprimer'),
                  onTap: () {
                    Navigator.pop(sheet);
                    _delete(m);
                  },
                ),
              if (!m.mine)
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: const Text('Signaler au staff'),
                  onTap: () {
                    Navigator.pop(sheet);
                    _report(m);
                  },
                ),
              if (!m.mine && info.canPost)
                ListTile(
                  leading: const Icon(Icons.alternate_email),
                  title: Text('Mentionner ${m.author}'),
                  onTap: () {
                    Navigator.pop(sheet);
                    _mention(m.author);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Copier le message'),
                onTap: () {
                  Navigator.pop(sheet);
                  Clipboard.setData(ClipboardData(text: m.content));
                  _toast('Message copié.');
                },
              ),
              if (m.canMute)
                ListTile(
                  leading: const Icon(Icons.volume_up_outlined),
                  title: const Text('Lever le silence'),
                  onTap: () {
                    Navigator.pop(sheet);
                    _unmute(m);
                  },
                ),
              if (m.canMute)
                for (final h in info.muteHours)
                  ListTile(
                    leading: const Icon(Icons.volume_off_outlined),
                    title: Text('Rendre muet ${_duration(h)}'),
                    onTap: () {
                      Navigator.pop(sheet);
                      _mute(m, h);
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }

  /// Citation : le chat tient sur une ligne, la citation aussi.
  void _quote(ChatMessage m) {
    final extrait = m.content.length > 120 ? '${m.content.substring(0, 120)}…' : m.content;
    _input.text = '« $extrait » @${m.author} ';
    _input.selection = TextSelection.collapsed(offset: _input.text.length);
  }

  Future<void> _pickReaction(ChatMessage m) async {
    final info = _info;
    if (info == null) return;
    final emoji = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final e in info.reactions)
                IconButton(
                  iconSize: 32,
                  icon: Text(e, style: const TextStyle(fontSize: 30)),
                  onPressed: () => Navigator.pop(sheet, e),
                ),
            ],
          ),
        ),
      ),
    );
    if (emoji != null) await _react(m, emoji);
  }

  Future<void> _pickMute(ChatMessage m) async {
    final info = _info;
    if (info == null) return;
    final hours = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final h in info.muteHours)
              ListTile(
                leading: const Icon(Icons.volume_off_outlined),
                title: Text('Silence ${_duration(h)}'),
                onTap: () => Navigator.pop(sheet, h),
              ),
          ],
        ),
      ),
    );
    if (hours != null) await _mute(m, hours);
  }

  Future<void> _confirmDelete(ChatMessage m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Supprimer ce message ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) await _delete(m);
  }

  void _mention(String author) {
    final text = _input.text;
    _input.text = '${text.isEmpty || text.endsWith(' ') ? text : '$text '}@$author ';
    _input.selection = TextSelection.collapsed(offset: _input.text.length);
  }

  Future<void> _unmute(ChatMessage m) async {
    try {
      await _api.unmute(m.userId);
      _toast('${m.author} peut de nouveau écrire.');
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  String _duration(int hours) => switch (hours) {
    1 => '1 heure',
    24 => '1 jour',
    168 => '1 semaine',
    _ => '$hours heures',
  };

  Future<void> _react(ChatMessage m, String emoji) async {
    try {
      final r = await _api.react(m.id, emoji);
      if (mounted) setState(() => m.reactions = r);
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _delete(ChatMessage m) async {
    try {
      await _api.delete(m.id);
      if (mounted) setState(() => _messages.removeWhere((x) => x.id == m.id));
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _report(ChatMessage m) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Signaler ce message'),
        content: TextField(
          controller: reason,
          maxLength: 200,
          decoration: const InputDecoration(hintText: 'Pourquoi ? (facultatif)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Signaler')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      _toast(await _api.report(m.id, reason.text));
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _mute(ChatMessage m, int hours) async {
    try {
      final until = await _api.mute(m.userId, hours);
      _toast('${m.author} est muet jusqu’au $until.');
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final online = _channel == null ? null : _online[_channel];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat'),
        actions: [
          if (online != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Row(
                children: [
                  const Icon(Icons.circle, size: 10, color: VeldraColors.success),
                  const SizedBox(width: 6),
                  Text('$online en ligne'),
                ],
              ),
            ),
        ],
        bottom: info == null || info.channels.length < 2
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final c in info.channels)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(label: Text(c.name), selected: c.slug == _channel, onSelected: (_) => _openChannel(c.slug)),
                        ),
                    ],
                  ),
                ),
              ),
      ),
      body: Column(
        children: [
          if (_error != null)
            MaterialBanner(
              content: Text(_error!),
              actions: [TextButton(onPressed: _loadInfo, child: const Text('Réessayer'))],
            ),
          Expanded(
            child: info == null && _error == null
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[_messages.length - 1 - i];
                      final previous = i + 1 < _messages.length ? _messages[_messages.length - 2 - i] : null;
                      return ChatBubble(
                        message: m,
                        grouped: previous != null && previous.userId == m.userId && previous.date == m.date,
                        showDate: previous == null || previous.date != m.date,
                        onLongPress: () => _actions(m),
                        onReaction: info != null && info.canPost ? (e) => _react(m, e) : null,
                        me: info?.me ?? '',
                        actions: ChatBubbleActions(
                          onReply: info != null && info.canPost && !m.mine ? () => _mention(m.author) : null,
                          onQuote: info != null && info.canPost ? () => _quote(m) : null,
                          onReact: info != null && info.canPost ? () => _pickReaction(m) : null,
                          onReport: !m.mine ? () => _report(m) : null,
                          onMute: m.canMute ? () => _pickMute(m) : null,
                          onUnmute: m.canMute ? () => _unmute(m) : null,
                          onDelete: m.canDelete ? () => _confirmDelete(m) : null,
                        ),
                      );
                    },
                  ),
          ),
          _Composer(controller: _input, info: info, sending: _sending, onSend: _send),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.info, required this.sending, required this.onSend});

  final TextEditingController controller;
  final ChatInfo? info;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final info = this.info;
    String? blocked;
    if (info != null && !info.canPost) blocked = 'Votre grade ne permet pas encore d’écrire dans le chat.';
    if (info?.mutedUntil != null) blocked = 'Vous êtes muet jusqu’au ${info!.mutedUntil}.';

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(
          color: VeldraColors.surface,
          border: Border(top: BorderSide(color: VeldraColors.border)),
        ),
        child: blocked != null
            ? Padding(
                padding: const EdgeInsets.all(8),
                child: Text(blocked, style: TextStyle(color: VeldraColors.textMuted)),
              )
            : Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: info?.maxLength ?? 500,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => onSend(),
                      decoration: const InputDecoration(hintText: 'Votre message…', counterText: '', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Envoyer',
                    onPressed: sending || info == null ? null : onSend,
                    icon: sending
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send),
                  ),
                ],
              ),
      ),
    );
  }
}
