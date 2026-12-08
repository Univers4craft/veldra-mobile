import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/admin_api.dart';
import '../../api/api_exception.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'admin_members.dart';
import 'admin_screens.dart';
import 'admin_staff.dart';

/// Accueil de l'administration : modules selon les droits du compte.
///
/// Rien ici n'est une protection : le serveur revérifie permission et code
/// secret à chaque appel. Cet écran ne fait qu'éviter d'afficher des entrées
/// qui seraient refusées.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  Map<String, dynamic>? _data;
  String? _error;

  AdminApi get _api => context.read<AdminApi>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await _api.get('');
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

  Future<void> _unlock() async {
    if (await askTotpCode(context, _api)) await _load();
  }

  Future<void> _lock() async {
    try {
      await _api.lock();
    } on ApiException {
      // Déjà verrouillé : rien à faire.
    }
    await _load();
  }

  void _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final perms = Map<String, dynamic>.from((d?['permissions'] as Map?) ?? const {});
    final counts = Map<String, dynamic>.from((d?['counts'] as Map?) ?? const {});
    final elevated = d?['elevated'] == true;
    bool can(String p) => perms[p] == true;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Administration'),
        actions: [if (elevated) IconButton(tooltip: 'Verrouiller', icon: const Icon(Icons.lock_outline), onPressed: _lock)],
      ),
      body: d == null
          ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    color: (elevated ? VeldraColors.success : VeldraColors.gold).withValues(alpha: 0.12),
                    child: ListTile(
                      leading: Icon(
                        elevated ? Icons.verified_user : Icons.lock,
                        color: elevated ? VeldraColors.success : VeldraColors.gold,
                      ),
                      title: Text(elevated ? 'Administration déverrouillée' : 'Administration verrouillée'),
                      subtitle: Text(
                        elevated
                            ? 'Elle se reverrouille seule après ${d['elevation_minutes']} minutes.'
                            : 'Le code de votre application d’authentification sera demandé avant toute action.',
                      ),
                      trailing: elevated ? null : FilledButton(onPressed: _unlock, child: const Text('Déverrouiller')),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (can('torrent.validate'))
                    _Tile(
                      Icons.fact_check_outlined,
                      'Torrents à valider',
                      badge: counts['pending_torrents'],
                      onTap: () => _open(const AdminTorrentsScreen()),
                    ),
                  if (can('moderation.view_reports'))
                    _Tile(
                      Icons.flag_outlined,
                      'Signalements',
                      badge: counts['open_reports'],
                      onTap: () => _open(const AdminReportsScreen()),
                    ),
                  if (can('moderation.warn')) _Tile(Icons.warning_amber, 'Avertissements', onTap: () => _open(const AdminWarningsScreen())),
                  if (can('admin.access')) _Tile(Icons.people_outline, 'Membres', onTap: () => _open(const AdminMembersScreen())),
                  if (can('staff.chat')) _Tile(Icons.forum_outlined, 'Chat du staff', onTap: () => _open(const AdminStaffChatScreen())),
                  if (can('admin.announcements'))
                    _Tile(Icons.campaign_outlined, 'Annonces', onTap: () => _open(const AdminAnnouncementsScreen())),
                  if (can('admin.settings')) _Tile(Icons.tune, 'Paramètres du site', onTap: () => _open(const AdminSettingsScreen())),
                  const SizedBox(height: 16),
                  Text(
                    'La console du propriétaire, la maintenance et le déploiement restent réservés au site.',
                    style: TextStyle(color: VeldraColors.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.icon, this.label, {required this.onTap, this.badge});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Object? badge;

  @override
  Widget build(BuildContext context) {
    final n = (badge as num?)?.toInt() ?? 0;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: Icon(icon, color: VeldraColors.primary),
        title: Text(label),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (n > 0) Badge(label: Text('$n'), backgroundColor: VeldraColors.danger),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
