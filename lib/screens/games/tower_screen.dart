import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../api/games_api.dart';
import '../../theme.dart';

/// Partie de Tower : monter étage par étage en évitant les pièges.
class TowerScreen extends StatefulWidget {
  const TowerScreen({super.key, required this.state, required this.onBalance});
  final Map<String, dynamic> state;
  final ValueChanged<double> onBalance;

  @override
  State<TowerScreen> createState() => _TowerScreenState();
}

class _TowerScreenState extends State<TowerScreen> {
  late Map<String, dynamic> _s = Map.of(widget.state);
  String _message = 'Choisissez une tuile à chaque étage. Encaissez quand vous voulez.';
  bool _busy = false;
  final Map<int, int> _path = {};

  int get _id => (_s['game_id'] as num).toInt();
  int get _tiles => (_s['tiles'] as num).toInt();
  int get _floor => (_s['current_floor'] as num?)?.toInt() ?? 0;
  int get _floors => (_s['floors'] as num?)?.toInt() ?? 8;
  bool get _active => _s['status'] == 'active';
  double get _multiplier => (_s['multiplier'] as num?)?.toDouble() ?? 1;

  Future<void> _call(Future<GameResult> Function(GamesApi) action, {int? tile}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final floor = _floor;
    try {
      final r = await action(context.read<GamesApi>());
      if (!mounted) return;
      setState(() {
        if (r.ok) {
          _s = {..._s, ...r.data};
          if (tile != null) _path[floor] = tile;
        }
        _message = r.message;
      });
      widget.onBalance(r.balance);
      if (r.data['is_trap'] == true) HapticFeedback.heavyImpact();
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final traps = {for (final t in (_s['floor_traps'] as List? ?? const [])) (t as num).toInt()};

    return Scaffold(
      appBar: AppBar(title: Text('Tower · niveau ${_s['level']}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                '×${_multiplier.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: VeldraColors.gold),
              ),
              Text('Étage $_floor / $_floors', style: const TextStyle(color: VeldraColors.textMuted)),
              const SizedBox(height: 8),
              Text(_message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  reverse: true,
                  children: [
                    for (var f = 0; f < _floors; f++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 28,
                              child: Text('${f + 1}', style: const TextStyle(color: VeldraColors.textMuted)),
                            ),
                            for (var t = 0; t < _tiles; t++)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 3),
                                  child: _Tile(
                                    passed: _path[f] == t,
                                    trap: !_active && f == _floor && traps.contains(t),
                                    current: _active && f == _floor,
                                    onTap: _active && f == _floor && !_busy
                                        ? () => _call((api) => api.reveal('tower', _id, t), tile: t)
                                        : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _active
                  ? FilledButton.icon(
                      onPressed: _busy || _floor == 0 ? null : () => _call((api) => api.cashout('tower', _id)),
                      icon: const Icon(Icons.savings_outlined),
                      label: const Text('Encaisser'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: VeldraColors.success),
                    )
                  : OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      child: const Text('Retour aux jeux'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.passed, required this.trap, required this.current, this.onTap});
  final bool passed;
  final bool trap;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = trap
        ? VeldraColors.danger
        : passed
        ? VeldraColors.success
        : current
        ? VeldraColors.primary.withValues(alpha: 0.35)
        : VeldraColors.surfaceRaised;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: 46,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: VeldraColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Center(child: Text(trap ? '💥' : (passed ? '✨' : ''), style: const TextStyle(fontSize: 20))),
      ),
    );
  }
}
