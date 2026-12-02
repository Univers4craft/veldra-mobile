import 'package:material_ui/material_ui.dart';

import 'account_screen.dart';
import 'chat_screen.dart';
import 'coming_soon.dart';

/// Navigation principale : une section par onglet, le chat à part entière.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Accueil'),
    NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'Chat'),
    NavigationDestination(icon: Icon(Icons.article_outlined), selectedIcon: Icon(Icons.article), label: 'Forum'),
    NavigationDestination(icon: Icon(Icons.casino_outlined), selectedIcon: Icon(Icons.casino), label: 'Jeux'),
    NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Compte'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const ComingSoon(
        title: 'Accueil',
        icon: Icons.home,
        text: 'Les dernières sorties, vos messages, les torrents et les favoris arrivent dans la prochaine version.',
      ),
      ChatScreen(active: _index == 1),
      const ComingSoon(title: 'Forum', icon: Icons.article, text: 'Le forum arrive dans la prochaine version.'),
      const ComingSoon(title: 'Jeux', icon: Icons.casino, text: 'Les mini-jeux arrivent bientôt, avec un petit bonus de chance réservé à l’application.'),
      const AccountScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        destinations: _destinations,
        onDestinationSelected: (i) => setState(() => _index = i),
      ),
    );
  }
}
