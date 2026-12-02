import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// Emoji et couleur de chaque jeu, pour la grille.
const Map<String, (String, Color)> gameLook = {
  'coinflip': ('🪙', Color(0xFFFFC34D)),
  'dice': ('🎲', Color(0xFF4F7CFF)),
  'roulette': ('🎡', Color(0xFFF04452)),
  'slots': ('🎰', Color(0xFFB36BFF)),
  'mines': ('💣', Color(0xFFFF8A3D)),
  'crash': ('🚀', Color(0xFF00D2B8)),
  'plinko': ('🔻', Color(0xFFFF5CA8)),
  'scratch': ('🎟️', Color(0xFFFFC34D)),
  'blackjack': ('🃏', Color(0xFF2ECC71)),
  'wheel': ('🎯', Color(0xFFF04452)),
  'higher_lower': ('↕️', Color(0xFF4F7CFF)),
  'keno': ('🔢', Color(0xFF00D2B8)),
  'lucky_boxes': ('🎁', Color(0xFFFF5CA8)),
  'video_poker': ('♠️', Color(0xFF2ECC71)),
  'baccarat': ('🂡', Color(0xFFB36BFF)),
  'sic_bo': ('🎲', Color(0xFFFF8A3D)),
  'dragon_tiger': ('🐉', Color(0xFFF04452)),
  'limbo': ('📈', Color(0xFF00D2B8)),
  'tower': ('🗼', Color(0xFF4F7CFF)),
  'dice_ou': ('⚖️', Color(0xFFFFC34D)),
  'rps': ('✊', Color(0xFFFF5CA8)),
  'memory': ('🧠', Color(0xFFB36BFF)),
  'bingo': ('🅱️', Color(0xFF2ECC71)),
  'coin_pusher': ('🪙', Color(0xFFFF8A3D)),
  'jackpot': ('💰', Color(0xFFFFC34D)),
  'battle': ('⚔️', Color(0xFFF04452)),
  'tournament': ('🏆', Color(0xFFFFC34D)),
};

(String, Color) lookOf(String id) => gameLook[id] ?? ('🎮', VeldraColors.primary);

/// Visuel du résultat, à partir des données renvoyées par le serveur.
String resultEmoji(String game, Map<String, dynamic> d) {
  switch (game) {
    case 'coinflip':
      return d['side'] == 'pile' ? '🪙 Pile' : '🪙 Face';
    case 'dice':
      return '🎲 ${d['die1']} + ${d['die2']} = ${d['sum']}';
    case 'roulette':
      final color = switch (d['color']) {
        'rouge' => '🔴',
        'noir' => '⚫',
        _ => '🟢',
      };
      return '$color ${d['slot']}';
    case 'slots':
      const symbols = {'cherry': '🍒', 'lemon': '🍋', 'bell': '🔔', 'star': '⭐', 'diamond': '💎', 'seven': '7️⃣'};
      final names = (d['symbols'] as List?)?.map((e) => e.toString()).toList() ?? const [];
      final reels = (d['reels'] as List?) ?? const [];
      return reels
          .map((i) {
            final n = (i as num).toInt();
            return n < names.length ? symbols[names[n]] ?? '❔' : '❔';
          })
          .join(' ');
    case 'crash':
      return '🚀 ×${d['crash_point']}';
    case 'limbo':
      return '📈 ×${d['roll']}';
    case 'dice_ou':
      return '⚖️ ${d['roll']}';
    case 'rps':
      const m = {'pierre': '✊', 'feuille': '✋', 'ciseaux': '✌️'};
      return '${m[d['player']] ?? ''}  vs  ${m[d['bot']] ?? ''}';
    case 'higher_lower':
      return '${d['card1']} → ${d['card2']}';
    case 'dragon_tiger':
      return '🐉 ${d['dragon']}  ·  🐯 ${d['tiger']}';
    case 'baccarat':
      return 'Joueur ${d['player_total']}  ·  Banque ${d['bank_total']}';
    case 'sic_bo':
      return '🎲 ${(d['dice'] as List?)?.join(' ') ?? ''}';
    default:
      return lookOf(game).$1;
  }
}
