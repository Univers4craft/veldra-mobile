import 'api_client.dart';
import 'models.dart';

/// Résultat d'une lecture de salon.
class ChatPage {
  ChatPage(this.messages, this.existing, this.reactions, this.online);
  final List<ChatMessage> messages;
  final Set<int> existing;
  final Map<int, List<ChatReaction>> reactions;
  final Map<String, int> online;
}

/// Accès au chat global, mêmes règles que le panneau du site.
class ChatApi {
  ChatApi(this._client);
  final ApiClient _client;

  Future<ChatInfo> info() async => ChatInfo.fromJson(await _client.get('/chat/salons'));

  ChatInfo? cachedInfo() {
    final d = _client.peek('/chat/salons');
    return d == null ? null : ChatInfo.fromJson(d);
  }

  Future<ChatPage> messages(String slug, {int after = 0, int before = 0, List<int> visible = const []}) async {
    final data = await _client.get(
      '/chat/$slug/messages',
      query: {
        if (after > 0) 'after': '$after',
        if (before > 0) 'before': '$before',
        if (visible.isNotEmpty) 'ids': visible.take(400).join(','),
      },
    );

    final reactions = <int, List<ChatReaction>>{};
    final raw = data['reactions'];
    if (raw is Map) {
      raw.forEach((key, value) {
        final id = int.tryParse('$key');
        if (id != null && value is List) {
          reactions[id] = [for (final r in value) ChatReaction.fromJson(Map<String, dynamic>.from(r as Map))];
        }
      });
    }

    final online = <String, int>{};
    final rawOnline = data['online'];
    if (rawOnline is Map) {
      rawOnline.forEach((k, v) => online['$k'] = (v as num?)?.toInt() ?? 0);
    }

    return ChatPage(
      [for (final m in (data['messages'] as List? ?? const [])) ChatMessage.fromJson(Map<String, dynamic>.from(m as Map))],
      {for (final id in (data['existing'] as List? ?? const [])) (id as num).toInt()},
      reactions,
      online,
    );
  }

  Future<ChatMessage> send(String slug, String content) async {
    final data = await _client.post('/chat/$slug', {'content': content});
    return ChatMessage.fromJson(Map<String, dynamic>.from(data['message'] as Map));
  }

  Future<List<ChatReaction>> react(int id, String emoji) async {
    final data = await _client.post('/chat/messages/$id/reaction', {'emoji': emoji});
    return [for (final r in (data['reactions'] as List? ?? const [])) ChatReaction.fromJson(Map<String, dynamic>.from(r as Map))];
  }

  Future<void> delete(int id) => _client.post('/chat/messages/$id/supprimer');

  Future<String> report(int id, String reason) async {
    final data = await _client.post('/chat/messages/$id/signaler', {'reason': reason});
    return (data['message'] ?? 'Signalement envoyé.').toString();
  }

  Future<String> mute(int userId, int hours) async {
    final data = await _client.post('/chat/membres/$userId/silence', {'hours': hours});
    return (data['until'] ?? '').toString();
  }

  Future<void> unmute(int userId) => _client.post('/chat/membres/$userId/silence/lever');
}
