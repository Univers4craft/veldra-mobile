import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../api/games_api.dart';
import '../../theme.dart';
import '../../widgets/format.dart';
import 'choice_picker.dart';
import 'game_visuals.dart';
import 'mines_screen.dart';
import 'tower_screen.dart';

/// Fiche d'un jeu : règle, choix, lancer et résultat animé.
class GameSheet extends StatefulWidget {
  const GameSheet({super.key, required this.game, required this.bonusPercent, required this.onBalance});
  final GameInfo game;
  final int bonusPercent;
  final ValueChanged<double> onBalance;

  @override
  State<GameSheet> createState() => _GameSheetState();
}

class _GameSheetState extends State<GameSheet> with SingleTickerProviderStateMixin {
  String? _choice;
  bool _busy = false;
  GameResult? _result;
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  bool get _interactive => widget.game.id == 'mines' || widget.game.id == 'tower';

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    final needs = ChoicePicker.needsChoice.contains(widget.game.id);
    if (needs && _choice == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Faites d’abord votre choix.')));
      return;
    }
    setState(() {
      _busy = true;
      _result = null;
    });
    _spin.repeat();
    HapticFeedback.lightImpact();
    try {
      final api = context.read<GamesApi>();
      // Un court suspense : la réponse du serveur est quasi instantanée.
      final results = await Future.wait([api.play(widget.game.id, _choice ?? ''), Future<void>.delayed(const Duration(milliseconds: 650))]);
      final r = results.first as GameResult;
      if (!mounted) return;
      if (r.ok) widget.onBalance(r.balance);

      if (r.ok && _interactive) {
        final nav = Navigator.of(context);
        nav.pop();
        await nav.push(
          MaterialPageRoute<void>(
            builder: (_) => widget.game.id == 'mines'
                ? MinesScreen(state: {...r.data, 'cost': r.cost}, onBalance: widget.onBalance)
                : TowerScreen(state: {...r.data, 'cost': r.cost}, onBalance: widget.onBalance),
          ),
        );
        return;
      }

      setState(() => _result = r);
      if (r.ok && r.reward > 0) HapticFeedback.mediumImpact();
    } on ApiException catch (e) {
      if (mounted) setState(() => _result = GameResult.fromJson({'ok': false, 'message': e.message, 'game': widget.game.id}));
    } finally {
      _spin.stop();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final (emoji, color) = lookOf(g.id);
    final r = _result;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(16)),
                  child: Text(emoji, style: const TextStyle(fontSize: 30)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                      Text('${g.cost} points la partie', style: const TextStyle(color: VeldraColors.gold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(g.description, style: const TextStyle(color: VeldraColors.textMuted)),
            if (widget.bonusPercent > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: VeldraColors.accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                child: Row(
                  children: [
                    const Text('📱', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Bonus mobile : une partie perdue a ${widget.bonusPercent} % de chances d’être rejouée gratuitement.',
                        style: const TextStyle(color: VeldraColors.accent, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            ChoicePicker(game: g.id, onChanged: (v) => _choice = v),
            const SizedBox(height: 18),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (child, anim) => ScaleTransition(
                scale: CurvedAnimation(parent: anim, curve: Curves.elasticOut),
                child: child,
              ),
              child: _busy
                  ? SizedBox(
                      key: const ValueKey('spin'),
                      height: 120,
                      child: Center(
                        child: AnimatedBuilder(
                          animation: _spin,
                          builder: (_, child) => Transform.rotate(angle: _spin.value * 2 * math.pi, child: child),
                          child: Text(emoji, style: const TextStyle(fontSize: 56)),
                        ),
                      ),
                    )
                  : r == null
                  ? const SizedBox(key: ValueKey('empty'), height: 0)
                  : _ResultCard(key: ValueKey(r.hashCode), result: r),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _busy ? null : _play,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(r == null ? 'Jouer · ${g.cost} pts' : 'Rejouer · ${g.cost} pts', style: const TextStyle(fontSize: 16)),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: color,
                foregroundColor: VeldraColors.background,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({super.key, required this.result});
  final GameResult result;

  @override
  Widget build(BuildContext context) {
    final r = result;
    final won = r.ok && r.reward > 0;
    final color = !r.ok ? VeldraColors.textMuted : (r.net >= 0 && won ? VeldraColors.success : VeldraColors.danger);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          if (r.ok) Text(resultEmoji(r.game, r.data), style: const TextStyle(fontSize: 34), textAlign: TextAlign.center),
          if (r.secondChance) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: VeldraColors.accent, borderRadius: BorderRadius.circular(20)),
              child: const Text(
                '📱 Seconde chance mobile',
                style: TextStyle(color: VeldraColors.background, fontWeight: FontWeight.w700, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(r.message, textAlign: TextAlign.center),
          if (r.ok) ...[
            const SizedBox(height: 8),
            Text(
              r.net >= 0 ? '+${r.net} points' : '−${-r.net} points',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: r.net >= 0 ? VeldraColors.success : VeldraColors.danger),
            ),
            if (r.reward > 0)
              Text('Gain ${r.reward} · mise ${r.cost}', style: const TextStyle(color: VeldraColors.textMuted, fontSize: 12)),
            Text('Solde : ${formatPoints(r.balance)}', style: const TextStyle(color: VeldraColors.textMuted)),
          ],
        ],
      ),
    );
  }
}
