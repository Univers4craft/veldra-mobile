import 'package:material_ui/material_ui.dart';

import '../screens/account_screen.dart';
import '../screens/admin/admin_screens.dart';
import '../screens/forum_screen.dart';
import '../screens/hit_and_run_screen.dart';
import '../screens/messages_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/torrent_screen.dart';

/// Navigation globale, pour ouvrir un écran depuis une notification même
/// quand l'application était fermée.
final navigatorKey = GlobalKey<NavigatorState>();

/// Onglet de la barre principale à afficher (0 accueil … 4 menu).
final shellTab = ValueNotifier<int?>(null);

/// Salon du chat à ouvrir (lien d'une mention).
final chatChannel = ValueNotifier<String?>(null);

/// Lien en attente : une notification touchée avant que l'écran principal
/// soit prêt (démarrage, connexion) est ouverte dès qu'il l'est.
String? _pending;

/// Ouvre l'écran de l'application qui correspond à un lien du site.
///
/// Les liens viennent des notifications du site (`/torrents/12`,
/// `/messages/3`, `/forum/sujets/8`, `/moderation/torrents`, `/#chat-general`…).
/// Un lien sans écran équivalent ouvre la liste des notifications.
void openSiteLink(String? url) {
  if (url == null || url.isEmpty) return;
  final nav = navigatorKey.currentState;
  if (nav == null || !shellReady) {
    _pending = url;
    return;
  }

  final screen = screenFor(url);
  if (screen == null) {
    final chat = RegExp(r'#chat-([a-z0-9-]+)').firstMatch(url);
    if (chat != null || url.startsWith('/chat')) {
      nav.popUntil((r) => r.isFirst);
      chatChannel.value = chat?.group(1);
      shellTab.value = 2;
    }
    return;
  }
  nav.push(MaterialPageRoute<void>(builder: (_) => screen));
}

bool shellReady = false;

/// Appelé par l'écran principal une fois affiché.
void openPendingLink() {
  shellReady = true;
  final url = _pending;
  _pending = null;
  if (url != null) openSiteLink(url);
}

/// Écran correspondant à un lien, ou null (chat, ou rien d'équivalent).
Widget? screenFor(String url) {
  final path = Uri.tryParse(url)?.path ?? url;
  int? id(String prefix) => int.tryParse(RegExp('^$prefix(\\d+)').firstMatch(path)?.group(1) ?? '');

  if (url.contains('#chat-') || path.startsWith('/chat')) return null;
  if (path.startsWith('/moderation/torrents')) return const AdminTorrentsScreen();
  if (path.startsWith('/moderation/signalements')) {
    final report = id('/moderation/signalements/');
    return report == null ? const AdminReportsScreen() : AdminReportScreen(id: report);
  }
  if (id('/torrents/') case final t?) return TorrentScreen(id: t, title: 'Torrent');
  if (id('/messages/') case final c?) return ConversationScreen(id: c, title: 'Conversation');
  if (path.startsWith('/messages')) return const MessagesScreen();
  if (id('/forum/sujets/') case final t?) return TopicScreen(id: t, title: 'Sujet');
  if (path.startsWith('/parametres/hit-and-run')) return const HitAndRunScreen();
  if (path.startsWith('/profil')) return const AccountScreen();
  return const NotificationsScreen();
}
