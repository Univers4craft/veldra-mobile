import 'api_client.dart';

class GameInfo {
  GameInfo.fromJson(Map<String, dynamic> j)
    : id = (j['id'] ?? '').toString(),
      name = (j['name'] ?? '').toString(),
      description = (j['description'] ?? '').toString(),
      cost = (j['cost'] as num?)?.toInt() ?? 0,
      category = (j['category'] ?? '').toString();
  final String id;
  final String name;
  final String description;
  final int cost;
  final String category;
}

class GamesCatalog {
  GamesCatalog.fromJson(Map<String, dynamic> j)
    : enabled = j['enabled'] == true,
      balance = (j['balance'] as num?)?.toDouble() ?? 0,
      categories = {for (final e in ((j['categories'] as Map?) ?? const {}).entries) e.key.toString(): e.value.toString()},
      games = [for (final g in (j['games'] as List? ?? const [])) GameInfo.fromJson(Map<String, dynamic>.from(g as Map))],
      bonusPercent = ((j['mobile_bonus'] as Map?)?['second_chance_percent'] as num?)?.toInt() ?? 0,
      bonusPerGame = {
        for (final e in (((j['mobile_bonus'] as Map?)?['per_game'] as Map?) ?? const {}).entries)
          e.key.toString(): (e.value as num).toInt(),
      },
      activeMines = _map((j['active'] as Map?)?['mines']),
      activeTower = _map((j['active'] as Map?)?['tower']);

  static Map<String, dynamic>? _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;

  final bool enabled;
  final double balance;
  final Map<String, String> categories;
  final List<GameInfo> games;
  final int bonusPercent;
  final Map<String, int> bonusPerGame;
  final Map<String, dynamic>? activeMines;
  final Map<String, dynamic>? activeTower;
}

/// Résultat d'une partie, tel que décidé par le serveur.
class GameResult {
  GameResult.fromJson(Map<String, dynamic> j)
    : ok = j['ok'] == true,
      message = (j['message'] ?? '').toString(),
      game = (j['game'] ?? '').toString(),
      result = (j['result'] ?? '').toString(),
      reward = (j['reward'] as num?)?.toInt() ?? 0,
      cost = (j['cost'] as num?)?.toInt() ?? 0,
      data = Map<String, dynamic>.from((j['data'] as Map?) ?? const {}),
      balance = (j['balance'] as num?)?.toDouble() ?? 0;

  final bool ok;
  final String message;
  final String game;
  final String result;
  final int reward;
  final int cost;
  final Map<String, dynamic> data;
  final double balance;

  bool get secondChance => data['mobile_second_chance'] == true;
  int get net => reward - cost;
}

/// Mini-jeux. L'application n'envoie que le jeu et le choix du joueur.
class GamesApi {
  GamesApi(this._client);
  final ApiClient _client;

  Future<GamesCatalog> catalog() async => GamesCatalog.fromJson(await _client.get('/jeux'));

  GamesCatalog? cachedCatalog() {
    final d = _client.peek('/jeux');
    return d == null ? null : GamesCatalog.fromJson(d);
  }

  Future<GameResult> play(String game, String choice) => _result(() => _client.post('/jeux/jouer', {'game': game, 'choice': choice}));

  Future<GameResult> reveal(String game, int gameId, int position) =>
      _result(() => _client.post('/jeux/$game/reveler', {'game_id': gameId, 'position': position}));

  Future<GameResult> cashout(String game, int gameId) => _result(() => _client.post('/jeux/$game/encaisser', {'game_id': gameId}));

  /// Un refus de jeu (solde, choix) revient en 422 avec le même format :
  /// on le présente comme un résultat, pas comme une panne.
  Future<GameResult> _result(Future<Map<String, dynamic>> Function() call) async {
    return GameResult.fromJson(await call());
  }
}
