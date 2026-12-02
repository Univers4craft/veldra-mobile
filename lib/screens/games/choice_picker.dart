import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// Saisie du choix du joueur, propre à chaque jeu.
///
/// Les valeurs envoyées sont exactement celles du site ; le serveur les
/// revalide toutes.
class ChoicePicker extends StatefulWidget {
  const ChoicePicker({super.key, required this.game, required this.onChanged});
  final String game;
  final ValueChanged<String?> onChanged;

  /// Jeux qui demandent un choix ; les autres se lancent directement.
  static const needsChoice = {
    'coinflip',
    'dice',
    'roulette',
    'crash',
    'limbo',
    'blackjack',
    'higher_lower',
    'keno',
    'video_poker',
    'baccarat',
    'sic_bo',
    'dragon_tiger',
    'dice_ou',
    'rps',
    'mines',
    'tower',
  };

  @override
  State<ChoicePicker> createState() => _ChoicePickerState();
}

class _ChoicePickerState extends State<ChoicePicker> {
  String? _option;
  double _value = 0;
  final Set<int> _keno = {};
  final List<bool> _keep = List.filled(5, true);
  int? _rouletteNumber;

  @override
  void initState() {
    super.initState();
    switch (widget.game) {
      case 'dice':
        _value = 7;
      case 'crash' || 'limbo':
        _value = 2;
      case 'dice_ou':
        _option = 'over';
        _value = 50;
    }
    _emit(switch (widget.game) {
      'dice' || 'crash' || 'limbo' || 'dice_ou' => _format(),
      'video_poker' => '',
      _ => null,
    });
  }

  void _emit(String? v) => WidgetsBinding.instance.addPostFrameCallback((_) => widget.onChanged(v));

  String _format() => switch (widget.game) {
    'dice' => _value.round().toString(),
    'crash' || 'limbo' => _value.toStringAsFixed(1),
    'dice_ou' => '${_option ?? 'over'}:${_value.round()}',
    _ => '',
  };

  Widget _options(Map<String, String> options) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in options.entries)
          ChoiceChip(
            label: Text(e.value, style: const TextStyle(fontSize: 15)),
            selected: _option == e.key,
            onSelected: (_) {
              setState(() {
                _option = e.key;
                _rouletteNumber = null;
              });
              widget.onChanged(e.key);
            },
          ),
      ],
    );
  }

  Widget _slider({required double min, required double max, int? divisions, required String Function(double) label}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label(_value),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: VeldraColors.gold),
        ),
        Slider(
          value: _value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: (v) {
            setState(() => _value = v);
            widget.onChanged(_format());
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (widget.game) {
      case 'coinflip':
        return _options({'pile': '🪙 Pile', 'face': '👑 Face'});
      case 'blackjack':
        return _options({'hit': '➕ Tirer', 'stand': '✋ Rester'});
      case 'higher_lower':
        return _options({'higher': '⬆️ Plus haut', 'lower': '⬇️ Plus bas'});
      case 'baccarat':
        return _options({'joueur': 'Joueur', 'banque': 'Banque', 'egalite': 'Égalité'});
      case 'dragon_tiger':
        return _options({'dragon': '🐉 Dragon', 'tiger': '🐯 Tigre', 'egalite': 'Égalité'});
      case 'sic_bo':
        return _options({'small': 'Petit (4-10)', 'big': 'Grand (11-17)', 'triple': 'Triple'});
      case 'rps':
        return _options({'pierre': '✊ Pierre', 'feuille': '✋ Feuille', 'ciseaux': '✌️ Ciseaux'});
      case 'mines':
        return _options({'1': 'Facile 5×5', '2': 'Moyen 6×6', '3': 'Difficile 7×7'});
      case 'tower':
        return _options({'1': 'Facile', '2': 'Moyen', '3': 'Difficile'});
      case 'dice':
        return _slider(min: 2, max: 12, divisions: 10, label: (v) => 'Somme visée : ${v.round()}');
      case 'crash':
        return _slider(min: 1.5, max: 10, divisions: 85, label: (v) => 'Encaisser à ×${v.toStringAsFixed(1)}');
      case 'limbo':
        return _slider(min: 1.1, max: 100, divisions: 989, label: (v) => 'Cible ×${v.toStringAsFixed(1)}');
      case 'dice_ou':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'over', label: Text('Au-dessus')),
                ButtonSegment(value: 'under', label: Text('En dessous')),
              ],
              selected: {_option ?? 'over'},
              onSelectionChanged: (s) {
                setState(() => _option = s.first);
                widget.onChanged(_format());
              },
            ),
            const SizedBox(height: 8),
            _slider(min: 2, max: 98, divisions: 96, label: (v) => 'Seuil : ${v.round()}'),
          ],
        );
      case 'roulette':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _options({'rouge': '🔴 Rouge', 'noir': '⚫ Noir', 'vert': '🟢 Zéro'}),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('ou un numéro :'),
                const SizedBox(width: 10),
                DropdownButton<int>(
                  value: _rouletteNumber,
                  hint: const Text('—'),
                  items: [for (var i = 0; i <= 36; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                  onChanged: (n) {
                    setState(() {
                      _rouletteNumber = n;
                      _option = null;
                    });
                    widget.onChanged(n == null ? null : 'num:$n');
                  },
                ),
              ],
            ),
          ],
        );
      case 'keno':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Choisissez 5 numéros (${_keno.length}/5)'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var n = 1; n <= 40; n++)
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: _keno.contains(n) ? VeldraColors.accent : VeldraColors.surfaceRaised,
                        foregroundColor: _keno.contains(n) ? VeldraColors.background : VeldraColors.text,
                      ),
                      onPressed: () {
                        setState(() {
                          if (!_keno.remove(n) && _keno.length < 5) _keno.add(n);
                        });
                        widget.onChanged(_keno.length == 5 ? (_keno.toList()..sort()).join(',') : null);
                      },
                      child: Text('$n'),
                    ),
                  ),
              ],
            ),
          ],
        );
      case 'video_poker':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Cartes à garder après la donne :'),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 5; i++)
                  FilterChip(
                    label: Text('${i + 1}'),
                    selected: _keep[i],
                    onSelected: (v) {
                      setState(() => _keep[i] = v);
                      widget.onChanged(_keep.every((k) => k) ? '' : 'keep:${_keep.map((k) => k ? '1' : '0').join()}');
                    },
                  ),
              ],
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
