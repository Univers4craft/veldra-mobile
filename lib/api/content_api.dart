import 'package:flutter/foundation.dart' show ValueNotifier;

import 'api_client.dart';
import 'content_models.dart';

/// Accueil, catalogue, messagerie et forum.
class ContentApi {
  ContentApi(this._client);
  final ApiClient _client;

  /// Freeleech global en cours, mis à jour à chaque lecture du catalogue.
  final freeleechEvent = ValueNotifier<String?>(null);

  ApiClient get client => _client;

  /// Dernier accueil connu, pour un affichage instantané (null sinon).
  HomeData? cachedHome() {
    final d = _client.peek('/accueil');
    return d == null ? null : HomeData.fromJson(d);
  }

  ({List<ForumCategory> categories, bool canCreate})? cachedForum() {
    final d = _client.peek('/forum');
    return d == null ? null : _forum(d);
  }

  Paged<TorrentSummary>? cachedTorrents({
    String q = '',
    bool freeleech = false,
    bool exclusive = false,
    String sort = 'recent',
    String? category,
  }) {
    final d = _client.peek('/torrents', query: _torrentQuery(q, 1, freeleech, exclusive, sort, category));
    return d == null ? null : Paged.fromJson(d, TorrentSummary.fromJson);
  }

  Map<String, String> _torrentQuery(String q, int page, bool freeleech, bool exclusive, String sort, String? category) => {
    if (q.isNotEmpty) 'q': q,
    'categorie': ?category,
    'page': '$page',
    if (freeleech) 'freeleech': '1',
    if (exclusive) 'exclusif': '1',
    'tri': sort,
  };

  Future<HomeData> home() async {
    final home = HomeData.fromJson(await _client.get('/accueil'));
    freeleechEvent.value = home.freeleechEvent;
    return home;
  }

  Future<Paged<TorrentSummary>> torrents({
    String q = '',
    int page = 1,
    bool freeleech = false,
    bool exclusive = false,
    String sort = 'recent',
    String? category,
  }) async {
    final data = await _client.get('/torrents', query: _torrentQuery(q, page, freeleech, exclusive, sort, category));
    freeleechEvent.value = freeleechReason(data);
    return Paged.fromJson(data, TorrentSummary.fromJson);
  }

  Future<List<Category>> categories() async => [
    for (final c in ((await _client.get('/categories'))['items'] as List? ?? const []))
      Category.fromJson(Map<String, dynamic>.from(c as Map)),
  ];

  Future<({List<int> bytes, String filename})> downloadTorrent(int id) => _client.download('/torrents/$id/fichier');

  Future<String?> nfo(int id) async => (await _client.get('/torrents/$id/nfo'))['nfo']?.toString();

  Future<void> replyComment(int torrentId, int commentId, String content) =>
      _client.post('/torrents/$torrentId/commentaires/$commentId/reponse', {'content': content});

  Future<({bool voted, int votes})> voteComment(int torrentId, int commentId) async {
    final d = await _client.post('/torrents/$torrentId/commentaires/$commentId/vote');
    return (voted: d['voted'] == true, votes: (d['votes'] as num?)?.toInt() ?? 0);
  }

  Future<TorrentDetail> torrent(int id, {int commentPage = 1}) async {
    final data = await _client.get('/torrents/$id', query: {'page': '$commentPage'});
    freeleechEvent.value = freeleechReason(data);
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

  Future<({List<ForumCategory> categories, bool canCreate})> forum() async => _forum(await _client.get('/forum'));

  ({List<ForumCategory> categories, bool canCreate}) _forum(Map<String, dynamic> data) {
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
    return ForumTopic.fromJson(
      Map<String, dynamic>.from(data['topic'] as Map),
      canReply: data['can_reply'] == true,
      canModerate: data['can_moderate'] == true,
      moveTargets: [for (final m in (data['move_targets'] as List? ?? const [])) MoveTarget.fromJson(Map<String, dynamic>.from(m as Map))],
    );
  }

  Future<void> replyTopic(int id, String content) => _client.post('/forum/sujets/$id/repondre', {'content': content});

  Future<int> createTopic(String slug, String title, String content) async =>
      ((await _client.post('/forum/$slug/sujets', {'title': title, 'content': content}))['id'] as num).toInt();

  Future<({bool liked, int likes})> like(int topicId, int postId) async {
    final data = await _client.post('/forum/sujets/$topicId/messages/$postId/aime');
    return (liked: data['liked'] == true, likes: (data['likes'] as num?)?.toInt() ?? 0);
  }

  Future<Paged<TopicSummary>> searchForum(String q, {int page = 1}) async =>
      Paged.fromJson(await _client.get('/forum/recherche', query: {'q': q, 'page': '$page'}), TopicSummary.fromJson);

  Future<void> editPost(int topicId, int postId, String content) =>
      _client.post('/forum/sujets/$topicId/messages/$postId/modifier', {'content': content});

  Future<void> deletePost(int topicId, int postId) => _client.post('/forum/sujets/$topicId/messages/$postId/supprimer');

  Future<bool> toggleSolution(int topicId, int postId) async =>
      (await _client.post('/forum/sujets/$topicId/messages/$postId/solution'))['solution'] == true;

  Future<bool> toggleSubscribe(int topicId) async => (await _client.post('/forum/sujets/$topicId/suivre'))['subscribed'] == true;

  Future<void> pinTopic(int id) => _client.post('/forum/sujets/$id/epingler');

  Future<void> lockTopic(int id) => _client.post('/forum/sujets/$id/verrouiller');

  Future<void> moveTopic(int id, String forum) => _client.post('/forum/sujets/$id/deplacer', {'forum': forum});

  Future<void> deleteTopic(int id) => _client.post('/forum/sujets/$id/supprimer');

  /// Réaction du forum (like, helpful, thanks) ; renvoie l'état et les compteurs.
  Future<({bool mine, Map<String, int> counts})> reactPost(int topicId, int postId, String reaction) async {
    final d = await _client.post('/forum/sujets/$topicId/messages/$postId/reaction', {'reaction': reaction});
    return (
      mine: d['mine'] == true,
      counts: {for (final e in ((d['counts'] as Map?) ?? const {}).entries) e.key.toString(): (e.value as num).toInt()},
    );
  }

  Future<Map<String, String>> reportReasons() async => {
    for (final e in (((await _client.get('/signaler'))['reasons'] as Map?) ?? const {}).entries) e.key.toString(): e.value.toString(),
  };

  Future<String> report(String type, int id, String reason, String details) async =>
      ((await _client.post('/signaler', {'type': type, 'id': id, 'reason': reason, 'details': details}))['message'] ??
              'Signalement envoyé.')
          .toString();

  Future<void> editPrivateMessage(int conversationId, int messageId, String content) =>
      _client.post('/messages/$conversationId/messages/$messageId/modifier', {'content': content});

  Future<String?> conversationAction(int id, String action, [Map<String, dynamic>? body]) async =>
      (await _client.post('/messages/$id/$action', body))['message']?.toString();

  Future<List<Map<String, dynamic>>> searchMessages(String q) async => [
    for (final i in ((await _client.get('/messages/recherche', query: {'q': q}))['items'] as List? ?? const []))
      Map<String, dynamic>.from(i as Map),
  ];
}
