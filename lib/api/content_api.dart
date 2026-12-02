import 'api_client.dart';
import 'content_models.dart';

/// Accueil, catalogue, messagerie et forum.
class ContentApi {
  ContentApi(this._client);
  final ApiClient _client;

  ApiClient get client => _client;

  Future<HomeData> home() async => HomeData.fromJson(await _client.get('/accueil'));

  Future<Paged<TorrentSummary>> torrents({
    String q = '',
    int page = 1,
    bool freeleech = false,
    bool exclusive = false,
    String sort = 'recent',
  }) async => Paged.fromJson(
    await _client.get(
      '/torrents',
      query: {if (q.isNotEmpty) 'q': q, 'page': '$page', if (freeleech) 'freeleech': '1', if (exclusive) 'exclusif': '1', 'tri': sort},
    ),
    TorrentSummary.fromJson,
  );

  Future<TorrentDetail> torrent(int id, {int commentPage = 1}) async {
    final data = await _client.get('/torrents/$id', query: {'page': '$commentPage'});
    return TorrentDetail.fromJson(
      Map<String, dynamic>.from(data['torrent'] as Map),
      canComment: data['can_comment'] == true,
      canDownload: data['can_download'] == true,
    );
  }

  Future<bool> toggleFavorite(int id) async => (await _client.post('/torrents/$id/favori'))['favorite'] == true;

  Future<void> comment(int id, String content) => _client.post('/torrents/$id/commentaires', {'content': content});

  Future<Paged<TorrentSummary>> favorites({int page = 1}) async =>
      Paged.fromJson(await _client.get('/favoris', query: {'page': '$page'}), TorrentSummary.fromJson);

  /// Adresse d'une capture, à charger avec [ApiClient.authHeaders].
  String screenshotUrl(String file) => _client.url('/captures/$file');

  Future<({List<Conversation> direct, List<Conversation> group, int unread})> inbox({bool archived = false}) async {
    final data = await _client.get('/messages', query: {if (archived) 'archives': '1'});
    List<Conversation> list(Object? raw) => [
      for (final c in ((raw as Map?)?['items'] as List? ?? const [])) Conversation.fromJson(Map<String, dynamic>.from(c as Map)),
    ];
    return (direct: list(data['direct']), group: list(data['group']), unread: (data['unread'] as num?)?.toInt() ?? 0);
  }

  Future<MessageThread> thread(int id, {int? page}) async =>
      MessageThread.fromJson(await _client.get('/messages/$id', query: {if (page != null) 'page': '$page'}));

  Future<void> reply(int id, String content) => _client.post('/messages/$id/repondre', {'content': content});

  Future<int> startConversation(String recipients, String subject, String content) async =>
      ((await _client.post('/messages', {'recipients': recipients, 'subject': subject, 'content': content}))['id'] as num).toInt();

  Future<({List<ForumCategory> categories, bool canCreate})> forum() async {
    final data = await _client.get('/forum');
    return (
      categories: [for (final c in (data['categories'] as List? ?? const [])) ForumCategory.fromJson(Map<String, dynamic>.from(c as Map))],
      canCreate: data['can_create_topic'] == true,
    );
  }

  Future<({Paged<TopicSummary> topics, bool canCreate})> forumTopics(String slug, {int page = 1}) async {
    final data = await _client.get('/forum/$slug', query: {'page': '$page'});
    return (
      topics: Paged.fromJson(Map<String, dynamic>.from(data['topics'] as Map), TopicSummary.fromJson),
      canCreate: data['can_create_topic'] == true,
    );
  }

  Future<ForumTopic> topic(int id, {int page = 1}) async {
    final data = await _client.get('/forum/sujets/$id', query: {'page': '$page'});
    return ForumTopic.fromJson(Map<String, dynamic>.from(data['topic'] as Map), canReply: data['can_reply'] == true);
  }

  Future<void> replyTopic(int id, String content) => _client.post('/forum/sujets/$id/repondre', {'content': content});

  Future<int> createTopic(String slug, String title, String content) async =>
      ((await _client.post('/forum/$slug/sujets', {'title': title, 'content': content}))['id'] as num).toInt();

  Future<({bool liked, int likes})> like(int topicId, int postId) async {
    final data = await _client.post('/forum/sujets/$topicId/messages/$postId/aime');
    return (liked: data['liked'] == true, likes: (data['likes'] as num?)?.toInt() ?? 0);
  }
}
