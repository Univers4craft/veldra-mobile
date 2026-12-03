import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/content_api.dart';
import '../api/content_models.dart';
import '../state/session_state.dart';
import '../theme.dart';
import '../widgets/adaptive.dart';
import '../widgets/common.dart';
import '../widgets/format.dart';
import '../widgets/torrent_tile.dart';
import 'account_screen.dart';
import 'favorites_screen.dart';
import 'games/games_screen.dart';
import 'messages_screen.dart';

/// Accueil : messages, dernières sorties et exclusivités.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeData? _home;
  String? _error;

  @override
  void initState() {
    super.initState();
    _home = context.read<ContentApi>().cachedHome();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<ContentApi>().home();
      if (mounted) {
        setState(() {
          _home = data;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionState>().user;
    final home = _home;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/icone.png', height: 28),
            const SizedBox(width: 10),
            const Text('Veldra', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Messages',
            onPressed: () => _push(const MessagesScreen()),
            icon: Badge(
              isLabelVisible: (home?.unreadMessages ?? 0) > 0,
              label: Text('${home?.unreadMessages ?? 0}'),
              child: const Icon(Icons.mail_outline),
            ),
          ),
          IconButton(tooltip: 'Mon compte', onPressed: () => _push(const AccountScreen()), icon: const Icon(Icons.account_circle_outlined)),
        ],
      ),
      body: ReadableWidth(
        child: home == null
            ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (user != null)
                      Text(
                        'Bonjour ${user.username} 👋',
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    if (user != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _Chip(icon: Icons.swap_vert, label: 'Ratio ${user.ratio == null ? '∞' : user.ratio!.toStringAsFixed(2)}'),
                          const SizedBox(width: 8),
                          _Chip(icon: Icons.toll, label: '${formatPoints(user.bonusPoints)} pts', color: VeldraColors.gold),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _Shortcut(
                            icon: Icons.mail_outline,
                            label: 'Messages',
                            badge: home.unreadMessages,
                            onTap: () => _push(const MessagesScreen()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Shortcut(icon: Icons.star_outline, label: 'Favoris', onTap: () => _push(const FavoritesScreen())),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Shortcut(icon: Icons.casino_outlined, label: 'Jeux', onTap: () => _push(const GamesScreen())),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FreeleechBanner(event: context.read<ContentApi>().freeleechEvent),
                    if (home.conversations.any((c) => c.unread > 0)) ...[
                      const SizedBox(height: 20),
                      Text('Messages non lus', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      for (final c in home.conversations.where((c) => c.unread > 0))
                        Card(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            leading: const Icon(Icons.mark_email_unread_outlined, color: VeldraColors.primary),
                            title: Text(c.subject.isEmpty ? c.partners : c.subject, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(c.preview, maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: Badge(label: Text('${c.unread}'), backgroundColor: VeldraColors.primary),
                            onTap: () => _push(ConversationScreen(id: c.id, title: c.subject.isEmpty ? c.partners : c.subject)),
                          ),
                        ),
                    ],
                    if (home.exclusives.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text('Exclusivités', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      for (final t in home.exclusives) TorrentTile(torrent: t),
                    ],
                    const SizedBox(height: 20),
                    Text('Dernières sorties', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    for (final t in home.latest) TorrentTile(torrent: t),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, this.color});
  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: VeldraColors.surfaceRaised, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color ?? VeldraColors.textMuted),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: color ?? VeldraColors.text, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.label, required this.onTap, this.badge = 0});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              Badge(
                isLabelVisible: badge > 0,
                label: Text('$badge'),
                child: Icon(icon, color: VeldraColors.primary),
              ),
              const SizedBox(height: 6),
              Text(label),
            ],
          ),
        ),
      ),
    );
  }
}
