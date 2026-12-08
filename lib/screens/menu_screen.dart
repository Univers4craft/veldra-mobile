import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/session_state.dart';
import '../theme.dart';
import '../widgets/format.dart';
import 'account_screen.dart';
import 'achievements_screen.dart';
import 'admin/admin_home.dart';
import 'app_settings_screen.dart';
import 'bug_report_screen.dart';
import 'favorites_screen.dart';
import 'games/games_screen.dart';
import 'hit_and_run_screen.dart';
import 'messages_screen.dart';
import 'notifications_screen.dart';
import 'web_login_screen.dart';
import 'wheel_screen.dart';

/// Tout ce qui n'a pas son onglet : jeux, messages, compte, administration…
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key, this.unreadMessages = 0, this.unreadNotifications = 0});

  final int unreadMessages;
  final int unreadNotifications;

  void _open(BuildContext context, Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionState>().user;

    return Scaffold(
      appBar: AppBar(title: const Text('Menu')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user != null)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: VeldraColors.primary,
                  child: Text(user.username.isEmpty ? '?' : user.username[0].toUpperCase(), style: const TextStyle(color: Colors.white)),
                ),
                title: Text(user.username, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${user.roleLabel} · ${formatPoints(user.bonusPoints)} pts'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(context, const AccountScreen()),
              ),
            ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 5 : 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              _Tile('🎡', 'Roue du jour', VeldraColors.accent, () => _open(context, const WheelScreen())),
              _Tile('🎰', 'Jeux', VeldraColors.gold, () => _open(context, const GamesScreen())),
              _Tile('✉️', 'Messages', VeldraColors.primary, () => _open(context, const MessagesScreen()), badge: unreadMessages),
              _Tile(
                '🔔',
                'Notifications',
                VeldraColors.accent,
                () => _open(context, const NotificationsScreen()),
                badge: unreadNotifications,
              ),
              _Tile('⭐', 'Favoris', VeldraColors.gold, () => _open(context, const FavoritesScreen())),
              _Tile('🌱', 'Suivi du seed', VeldraColors.success, () => _open(context, const HitAndRunScreen())),
              _Tile('👤', 'Mon compte', VeldraColors.primary, () => _open(context, const AccountScreen())),
              _Tile('💻', 'Connexion au site', VeldraColors.accent, () => _open(context, const WebLoginScreen())),
              _Tile('🏆', 'Succès', VeldraColors.gold, () => _open(context, const AchievementsScreen())),
              _Tile('⚙️', 'Paramètres', VeldraColors.textMuted, () => _open(context, const AppSettingsScreen())),
              _Tile('🐞', 'Signaler un bug', VeldraColors.danger, () => _open(context, const BugReportScreen())),
            ],
          ),
          if (user?.staff ?? false) ...[
            const SizedBox(height: 16),
            Card(
              color: VeldraColors.danger.withValues(alpha: 0.1),
              child: ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined, color: VeldraColors.danger),
                title: const Text('Administration'),
                subtitle: const Text('Modération, membres, chat du staff…'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(context, const AdminHomeScreen()),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.emoji, this.label, this.color, this.onTap, {this.badge = 0});
  final String emoji;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VeldraColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: VeldraColors.border),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color.withValues(alpha: 0.18), VeldraColors.surface],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: badge > 0,
                label: Text('$badge'),
                child: Text(emoji, style: const TextStyle(fontSize: 30)),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
