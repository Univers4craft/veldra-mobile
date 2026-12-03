import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../api/games_api.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/format.dart';
import '../wheel_screen.dart';
import 'game_sheet.dart';
import 'game_visuals.dart';
import 'mines_screen.dart';
import 'tower_screen.dart';

/// Mini-jeux : solde, bonus mobile, catalogue par catégorie.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key});

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  GamesCatalog? _catalog;
  double _balance = 0;
  String? _category;
  String? _error;

  @override
  void initState() {
    super.initState();
    _catalog = context.read<GamesApi>().cachedCatalog();
    _balance = _catalog?.balance ?? 0;
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await context.read<GamesApi>().catalog();
      if (!mounted) return;
      setState(() {
        _catalog = c;
        _balance = c.balance;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _setBalance(double b) {
    if (mounted) setState(() => _balance = b);
  }

  Future<void> _open(GameInfo g) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: VeldraColors.surface,
      builder: (_) => GameSheet(game: g, bonusPercent: _catalog?.bonusPerGame[g.id] ?? 0, onBalance: _setBalance),
    );
    _load();
  }

  Future<void> _resume(String game, Map<String, dynamic> state) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            game == 'mines' ? MinesScreen(state: state, onBalance: _setBalance) : TowerScreen(state: state, onBalance: _setBalance),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = _catalog;
    return Scaffold(
      appBar: AppBar(title: const Text('Mini-jeux')),
      body: c == null
          ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : !c.enabled
          ? const EmptyState(icon: Icons.casino_outlined, text: 'Les mini-jeux sont désactivés pour le moment.')
          : RefreshIndicator(onRefresh: _load, child: _body(c)),
    );
  }

  Widget _body(GamesCatalog c) {
    final games = c.games.where((g) => _category == null || g.category == _category).toList();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BalanceCard(balance: _balance),
                const SizedBox(height: 10),
                Card(
                  color: VeldraColors.accent.withValues(alpha: 0.12),
                  child: ListTile(
                    leading: const Text('🎡', style: TextStyle(fontSize: 28)),
                    title: const Text('Roue du jour', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('Un tour gratuit par jour : points, upload ou freeleech 24 h.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WheelScreen()));
                      _load();
                    },
                  ),
                ),
                if (c.bonusPerGame.isNotEmpty) ...[const SizedBox(height: 10), _BonusBanner(games: c.bonusPerGame.length)],
                if (c.activeMines != null)
                  _ResumeTile(label: 'Partie de Mines en cours', emoji: '💣', onTap: () => _resume('mines', c.activeMines!)),
                if (c.activeTower != null)
                  _ResumeTile(label: 'Partie de Tower en cours', emoji: '🗼', onTap: () => _resume('tower', c.activeTower!)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: const Text('Tous'),
                          selected: _category == null,
                          onSelected: (_) => setState(() => _category = null),
                        ),
                      ),
                      for (final e in c.categories.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(e.value),
                            selected: _category == e.key,
                            onSelected: (_) => setState(() => _category = e.key),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
            ),
            itemCount: games.length,
            itemBuilder: (_, i) => _GameCard(game: games[i], bonus: c.bonusPerGame[games[i].id] ?? 0, onTap: () => _open(games[i])),
          ),
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.balance});
  final double balance;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [VeldraColors.primary, VeldraColors.accent]),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Text('🪙', style: TextStyle(fontSize: 38)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Vos points bonus', style: TextStyle(color: Colors.white70)),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: balance),
                  duration: const Duration(milliseconds: 600),
                  builder: (_, v, _) => Text(
                    formatPoints(v),
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BonusBanner extends StatelessWidget {
  const _BonusBanner({required this.games});
  final int games;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: VeldraColors.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VeldraColors.accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Text('📱', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Bonus mobile sur $games jeux : une partie perdue peut être rejouée gratuitement. '
              'Calculé par le site, pas par l’application.',
              style: const TextStyle(color: VeldraColors.accent, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResumeTile extends StatelessWidget {
  const _ResumeTile({required this.label, required this.emoji, required this.onTap});
  final String label;
  final String emoji;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: ListTile(
        leading: Text(emoji, style: const TextStyle(fontSize: 24)),
        title: Text(label),
        trailing: const Text(
          'Reprendre',
          style: TextStyle(color: VeldraColors.primary, fontWeight: FontWeight.w700),
        ),
        onTap: onTap,
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.bonus, required this.onTap});
  final GameInfo game;
  final int bonus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (emoji, color) = lookOf(game.id);
    return Material(
      color: VeldraColors.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: VeldraColors.border),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [color.withValues(alpha: 0.22), VeldraColors.surface],
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 34)),
                  const Spacer(),
                  if (bonus > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: VeldraColors.accent, borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        '📱+$bonus %',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: VeldraColors.background),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                game.name,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                '${game.cost} pts',
                style: const TextStyle(color: VeldraColors.gold, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
