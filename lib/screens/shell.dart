import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/session_state.dart';
import '../navigation/site_links.dart';
import '../update/update_dialog.dart';
import '../widgets/adaptive.dart';

import '../notifications/notification_checker.dart';
import 'chat_screen.dart';
import 'forum_screen.dart';
import 'home_screen.dart';
import 'menu_screen.dart';
import 'torrents_screen.dart';

/// Navigation principale : une section par onglet, le chat à part entière.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;
  final _visited = <int>{0};
  int _unreadMessages = 0;
  int _unreadNotifications = 0;
  Timer? _live;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    shellTab.addListener(_onTabRequest);
    _startNotifications();
    _goLive(true);
    // Une vérification discrète par lancement : sans réseau ou sans nouvelle
    // version, rien ne s'affiche.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Une notification touchée au lancement ouvre son écran.
      openPendingLink();
      await _offerBiometric();
      if (mounted) await checkForUpdateOnce(context);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    shellTab.removeListener(_onTabRequest);
    shellReady = false;
    _live?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final open = state == AppLifecycleState.resumed;
    if (open) _refreshBadges();
    _goLive(open);
  }

  /// Application ouverte : les notifications (mentions dans le chat,
  /// messages…) arrivent en une demi-minute, sans attendre la vérification
  /// en arrière-plan d'Android (15 minutes au mieux).
  void _goLive(bool on) {
    _live?.cancel();
    if (on) _live = Timer.periodic(const Duration(seconds: 30), (_) => _refreshBadges());
  }

  void _onTabRequest() {
    final i = shellTab.value;
    if (i == null) return;
    shellTab.value = null;
    _select(i);
  }

  Future<void> _startNotifications() async {
    await NotificationChecker.requestPermission();
    await NotificationChecker.syncWithSystem();
    await NotificationChecker.schedule();
    await _refreshBadges();
  }

  /// À chaque retour dans l'application : alertes en attente et pastilles.
  Future<void> _refreshBadges() async {
    try {
      final data = await NotificationChecker.check();
      if (!mounted || data == null) return;
      setState(() {
        _unreadNotifications = (data['unread_notifications'] as num?)?.toInt() ?? 0;
        _unreadMessages = [for (final c in (data['conversations'] as List? ?? const [])) ((c as Map)['unread'] as num?)?.toInt() ?? 0]
            .fold(0, (a, b) => a + b);
      });
    } catch (_) {
      // Hors ligne : les pastilles attendront.
    }
  }

  /// Après un enregistrement des identifiants, propose l'empreinte une fois.
  Future<void> _offerBiometric() async {
    final session = context.read<SessionState>();
    if (!session.offerBiometric) return;
    session.offerBiometric = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Utiliser l’empreinte ?'),
        content: const Text('Vous pourrez ouvrir Veldra et vous reconnecter avec votre empreinte, sans ressaisir vos identifiants.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Non merci')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Activer')),
        ],
      ),
    );
    if (ok == true && await session.credentials.authenticate('Activer la connexion par empreinte')) {
      await session.credentials.setBiometric(true);
    }
  }

  List<NavigationDestination> get _destinations => [
    const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Accueil'),
    const NavigationDestination(icon: Icon(Icons.download_outlined), selectedIcon: Icon(Icons.download), label: 'Torrents'),
    const NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Chat'),
    const NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'Forum'),
    NavigationDestination(
      icon: Badge(
        isLabelVisible: _unreadMessages + _unreadNotifications > 0,
        label: Text('${_unreadMessages + _unreadNotifications}'),
        child: const Icon(Icons.menu),
      ),
      selectedIcon: const Icon(Icons.menu_open),
      label: 'Menu',
    ),
  ];

  Widget _page(int i) => switch (i) {
    0 => const HomeScreen(),
    1 => const TorrentsScreen(),
    2 => ChatScreen(active: _index == 2),
    3 => const ForumScreen(),
    _ => MenuScreen(unreadMessages: _unreadMessages, unreadNotifications: _unreadNotifications),
  };

  void _select(int i) {
    setState(() {
      _index = i;
      _visited.add(i);
    });
    if (i == 4) _refreshBadges();
  }

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations;
    // Un onglet n'est construit qu'à sa première visite : inutile de
    // charger le forum ou le menu au démarrage.
    final pages = IndexedStack(
      index: _index,
      children: [for (var i = 0; i < destinations.length; i++) _visited.contains(i) ? _page(i) : const SizedBox.shrink()],
    );

    // Tablette, pliant ouvert, écran large : rail sur le côté. Le passage de
    // l'un à l'autre se fait à chaud, l'onglet ouvert et son état restent.
    if (Adaptive.isMedium(context)) {
      final extended = MediaQuery.sizeOf(context).width >= 1200;
      return Scaffold(
        body: Row(
          children: [
            SafeArea(
              right: false,
              child: NavigationRail(
                selectedIndex: _index,
                extended: extended,
                labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                onDestinationSelected: _select,
                destinations: [
                  for (final d in destinations) NavigationRailDestination(icon: d.icon, selectedIcon: d.selectedIcon, label: Text(d.label)),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: pages),
          ],
        ),
      );
    }

    return Scaffold(
      body: pages,
      bottomNavigationBar: NavigationBar(selectedIndex: _index, destinations: destinations, onDestinationSelected: _select),
    );
  }
}
