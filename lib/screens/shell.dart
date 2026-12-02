import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/session_state.dart';
import '../update/update_dialog.dart';
import '../update/update_service.dart';

import 'chat_screen.dart';
import 'forum_screen.dart';
import 'games/games_screen.dart';
import 'home_screen.dart';
import 'torrents_screen.dart';

/// Navigation principale : une section par onglet, le chat à part entière.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _visited = <int>{0};

  @override
  void initState() {
    super.initState();
    // Une vérification discrète par lancement : sans réseau ou sans nouvelle
    // version, rien ne s'affiche.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _offerBiometric();
      await _checkUpdate();
    });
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

  Future<void> _checkUpdate() async {
    final service = context.read<UpdateService>();
    try {
      final update = await service.check();
      if (update != null && mounted) await showUpdateDialog(context, update, service);
    } catch (_) {
      // Vérification facultative : une erreur réseau ne gêne pas l'utilisation.
    }
  }

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Accueil'),
    NavigationDestination(icon: Icon(Icons.download_outlined), selectedIcon: Icon(Icons.download), label: 'Torrents'),
    NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'Chat'),
    NavigationDestination(icon: Icon(Icons.article_outlined), selectedIcon: Icon(Icons.article), label: 'Forum'),
    NavigationDestination(icon: Icon(Icons.casino_outlined), selectedIcon: Icon(Icons.casino), label: 'Jeux'),
  ];

  Widget _page(int i) => switch (i) {
    0 => const HomeScreen(),
    1 => const TorrentsScreen(),
    2 => ChatScreen(active: _index == 2),
    3 => const ForumScreen(),
    _ => const GamesScreen(),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Un onglet n'est construit qu'à sa première visite : inutile de
      // charger le forum ou les jeux au démarrage.
      body: IndexedStack(
        index: _index,
        children: [for (var i = 0; i < _destinations.length; i++) _visited.contains(i) ? _page(i) : const SizedBox.shrink()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        destinations: _destinations,
        onDestinationSelected: (i) => setState(() {
          _index = i;
          _visited.add(i);
        }),
      ),
    );
  }
}
