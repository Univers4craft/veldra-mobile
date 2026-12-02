import 'package:material_ui/material_ui.dart';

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
