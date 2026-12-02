import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../api/games_api.dart';
import '../../theme.dart';

/// Partie de Mines : révéler des cases sûres, encaisser avant la mine.
class MinesScreen extends StatefulWidget {
  const MinesScreen({super.key, required this.state, required this.onBalance});
  final Map<String, dynamic> state;
  final ValueChanged<double> onBalance;

  @override
  State<MinesScreen> createState() => _MinesScreenState();
}

class _MinesScreenState extends State<MinesScreen> {
  late Map<String, dynamic> _s = Map.of(widget.state);
  String _message = 'Révélez des cases. Encaissez quand vous voulez.';
  bool _busy = false;

  int get _id => (_s['game_id'] as num).toInt();
  int get _size => (_s['grid_size'] as num).toInt();
  Set<int> get _revealed => {for (final r in (_s['revealed'] as List? ?? const [])) (r as num).toInt()};
  Set<int> get _mines => {for (final r in (_s['mines'] as List? ?? const [])) (r as num).toInt()};
  bool get _active => _s['status'] == 'active';
  double get _multiplier => (_s['multiplier'] as num?)?.toDouble() ?? 1;

  Future<void> _call(Future<GameResult> Function(GamesApi) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final r = await action(context.read<GamesApi>());
      if (!mounted) return;
      setState(() {
        if (r.ok) _s = {..._s, ...r.data};
        _message = r.message;
      });
      widget.onBalance(r.balance);
      if (r.data['hit'] == true) HapticFeedback.heavyImpact();
      if (r.reward > 0) HapticFeedback.mediumImpact();
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final revealed = _revealed;
    final mines = _mines;
    final cost = (_s['cost'] as num?)?.toInt() ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text('Mines · niveau ${_s['level']}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _Info('Multiplicateur', '×${_multiplier.toStringAsFixed(2)}', VeldraColors.gold),
                  _Info('Mines', '${_s['mine_count']}', VeldraColors.danger),
                  if (cost > 0) _Info('Gain actuel', '${(cost * _multiplier).round()} pts', VeldraColors.success),
                ],
              ),
              const SizedBox(height: 12),
              Text(_message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: GridView.count(
                      crossAxisCount: _size,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        for (var i = 0; i < _size * _size; i++)
                          _Cell(
                            revealed: revealed.contains(i),
                            mine: mines.contains(i),
                            enabled: _active && !_busy && !revealed.contains(i),
                            onTap: () => _call((api) => api.reveal('mines', _id, i)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _active
                  ? FilledButton.icon(
                      onPressed: _busy || revealed.isEmpty ? null : () => _call((api) => api.cashout('mines', _id)),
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

class _Cell extends StatelessWidget {
  const _Cell({required this.revealed, required this.mine, required this.enabled, required this.onTap});
  final bool revealed;
  final bool mine;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = mine ? VeldraColors.danger : (revealed ? VeldraColors.success : VeldraColors.surfaceRaised);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: color.withValues(alpha: revealed || mine ? 0.85 : 1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: VeldraColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: enabled ? onTap : null,
        child: Center(child: Text(mine ? '💣' : (revealed ? '💎' : ''), style: const TextStyle(fontSize: 22))),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color),
        ),
        Text(label, style: const TextStyle(fontSize: 12, color: VeldraColors.textMuted)),
      ],
    );
  }
}
