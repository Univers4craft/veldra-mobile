import 'api_client.dart';

class WheelPrize {
  WheelPrize.fromJson(Map<String, dynamic> j)
    : id = (j['id'] ?? '').toString(),
      kind = (j['kind'] ?? '').toString(),
      label = (j['label'] ?? '').toString(),
      percent = (j['percent'] as num?)?.toDouble() ?? 0;
  final String id;
  final String kind;
  final String label;
  final double percent;
}

class WheelState {
  WheelState.fromJson(Map<String, dynamic> j)
    : enabled = j['enabled'] == true,
      available = j['available'] == true,
      secondsLeft = (j['seconds_left'] as num?)?.toInt() ?? 0,
      streak = (j['streak'] as num?)?.toInt() ?? 0,
      spins = (j['spins'] as num?)?.toInt() ?? 0,
      prizes = [for (final p in (j['prizes'] as List? ?? const [])) WheelPrize.fromJson(Map<String, dynamic>.from(p as Map))];
  final bool enabled;
  final bool available;
  final int secondsLeft;
  final int streak;
  final int spins;
  final List<WheelPrize> prizes;
}

class WheelSpin {
  WheelSpin.fromJson(Map<String, dynamic> j)
    : index = (j['index'] as num?)?.toInt() ?? 0,
      message = (j['message'] ?? '').toString(),
      balance = (j['balance'] as num?)?.toDouble() ?? 0,
      wheel = WheelState.fromJson(Map<String, dynamic>.from((j['wheel'] as Map?) ?? const {}));
  final int index;
  final String message;
  final double balance;
  final WheelState wheel;
}

class Achievement {
  Achievement.fromJson(Map<String, dynamic> j)
    : slug = (j['slug'] ?? '').toString(),
      name = (j['name'] ?? '').toString(),
      description = (j['description'] ?? '').toString(),
      color = (j['color'] ?? '').toString(),
      owned = j['owned'] == true,
      awardedAt = j['awarded_at']?.toString();
  final String slug;
  final String name;
  final String description;
  final String color;
  final bool owned;
  final String? awardedAt;
}

/// Roue de la fortune, succès et rapport de bug : tout est décidé par le site.
class RewardsApi {
  RewardsApi(this._client);
  final ApiClient _client;

  Future<WheelState> wheel() async => WheelState.fromJson(await _client.get('/roue'));

  Future<WheelSpin> spin() async => WheelSpin.fromJson(await _client.post('/roue/tourner'));

  Future<List<Achievement>> achievements() async {
    final data = await _client.get('/succes');
    return [for (final a in (data['achievements'] as List? ?? const [])) Achievement.fromJson(Map<String, dynamic>.from(a as Map))];
  }

  Future<bool> bugReportsEnabled() async => (await _client.get('/rapport-bug'))['enabled'] == true;

  /// Crée le rapport ; renvoie le message de confirmation du site.
  Future<String> sendBugReport(Map<String, String> report) async {
    final data = await _client.post('/rapport-bug', report);
    return (data['message'] ?? 'Rapport envoyé, merci !').toString();
  }
}
