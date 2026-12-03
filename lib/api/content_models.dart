int _int(Object? v) => (v as num?)?.toInt() ?? 0;
String _str(Object? v) => (v ?? '').toString();
List<Map<String, dynamic>> _maps(Object? v) => [for (final e in (v as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

/// Liste paginée renvoyée par l'API.
class Paged<T> {
  Paged(this.items, this.page, this.pages, this.total);

  factory Paged.fromJson(Map<String, dynamic> j, T Function(Map<String, dynamic>) map) => Paged(
    [for (final m in _maps(j['items'])) map(m)],
    _int(j['page']).clamp(1, 1 << 30),
    _int(j['pages']).clamp(1, 1 << 30),
    _int(j['total']),
  );

  final List<T> items;
  final int page;
  final int pages;
  final int total;
  bool get hasMore => page < pages;
}

class TorrentSummary {
  TorrentSummary.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      title = _str(j['title']),
      category = j['category']?.toString(),
      sizeBytes = _int(j['size_bytes']),
      seeders = _int(j['seeders']),
      leechers = _int(j['leechers']),
      completed = _int(j['completed']),
      freeleech = j['freeleech'] == true,
      exclusive = j['exclusive'] == true,
      favorite = j['favorite'] == true,
      uploader = j['uploader']?.toString(),
      team = j['team']?.toString(),
      labels = [for (final l in (j['labels'] as List? ?? const [])) l.toString()],
      commentCount = _int(j['comment_count']),
      preview = j['preview']?.toString(),
      createdAt = _str(j['created_at']);

  final int id;
  final String title;
  final String? category;
  final int sizeBytes;
  final int seeders;
  final int leechers;
  final int completed;
  final bool freeleech;
  final bool exclusive;
  bool favorite;
  final String? uploader;
  final String? team;
  final List<String> labels;
  final int commentCount;
  final String? preview;
  final String createdAt;
}

class TorrentComment {
  TorrentComment.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      author = _str(j['author']),
      html = _str(j['content_html']),
      votes = _int(j['votes']),
      voted = j['voted'] == true,
      parentId = (j['parent_id'] as num?)?.toInt(),
      reply = j['reply'] == true,
      createdAt = _str(j['created_at']);
  final int id;
  final String author;
  final String html;
  int votes;
  bool voted;
  final int? parentId;
  final bool reply;
  final String createdAt;
}

class TorrentDetail extends TorrentSummary {
  TorrentDetail.fromJson(super.j, {required this.canComment, required this.canDownload})
    : descriptionHtml = _str(j['description_html']),
      attributes = {
        for (final a in _maps(j['attributes'])) _str(a['group']): [for (final v in (a['values'] as List? ?? const [])) v.toString()],
      },
      tags = [for (final t in (j['tags'] as List? ?? const [])) t.toString()],
      screenshots = [for (final s in (j['screenshots'] as List? ?? const [])) s.toString()],
      files = [for (final f in _maps(j['files'])) (path: _str(f['path']), size: _int(f['size_bytes']))],
      comments = Paged.fromJson(Map<String, dynamic>.from(j['comments'] as Map? ?? const {}), TorrentComment.fromJson),
      super.fromJson();

  final String descriptionHtml;
  final Map<String, List<String>> attributes;
  final List<String> tags;
  final List<String> screenshots;
  final List<({String path, int size})> files;
  final Paged<TorrentComment> comments;
  final bool canComment;
  final bool canDownload;
}

class Conversation {
  Conversation.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      subject = _str(j['subject']),
      group = j['group'] == true,
      partners = _str(j['partners']),
      preview = _str(j['preview']),
      unread = _int(j['unread']),
      lastMessageAt = _str(j['last_message_at']);
  final int id;
  final String subject;
  final bool group;
  final String partners;
  final String preview;
  final int unread;
  final String lastMessageAt;
}

class PrivateMessage {
  PrivateMessage.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      author = _str(j['author']),
      mine = j['mine'] == true,
      system = j['system'] == true,
      content = _str(j['content']),
      canEdit = j['can_edit'] == true,
      edited = j['edited'] == true,
      read = j['read'] == true,
      html = _str(j['content_html']),
      createdAt = _str(j['created_at']);
  final int id;
  final String author;
  final bool mine;
  final bool system;
  final String content;
  final bool canEdit;
  final bool edited;
  final bool read;
  final String html;
  final String createdAt;
}

class MessageThread {
  MessageThread.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      title = _str(j['title']),
      group = j['group'] == true,
      owner = j['owner'] == true,
      archived = j['archived'] == true,
      participants = [
        for (final p in _maps(j['participants'])) (id: _int(p['id']), username: _str(p['username']), owner: p['owner'] == true),
      ],
      messages = Paged.fromJson(j, PrivateMessage.fromJson);
  final int id;
  final String title;
  final bool group;
  final bool owner;
  final bool archived;
  final List<({int id, String username, bool owner})> participants;
  final Paged<PrivateMessage> messages;
}

class ForumSummary {
  ForumSummary.fromJson(Map<String, dynamic> j)
    : slug = _str(j['slug']),
      name = _str(j['name']),
      description = _str(j['description']),
      topicCount = _int(j['topic_count']),
      postCount = _int(j['post_count']),
      lastTopicTitle = j['last_topic_title']?.toString(),
      lastPoster = j['last_poster']?.toString(),
      unread = _int(j['unread']);
  final String slug;
  final String name;
  final String description;
  final int topicCount;
  final int postCount;
  final String? lastTopicTitle;
  final String? lastPoster;
  final int unread;
}

class ForumCategory {
  ForumCategory.fromJson(Map<String, dynamic> j)
    : name = _str(j['name']),
      forums = [for (final f in _maps(j['forums'])) ForumSummary.fromJson(f)];
  final String name;
  final List<ForumSummary> forums;
}

class TopicSummary {
  TopicSummary.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      title = _str(j['title']),
      pinned = j['pinned'] == true,
      locked = j['locked'] == true,
      postCount = _int(j['post_count']),
      author = _str(j['author']),
      lastPoster = _str(j['last_poster']),
      lastPostAt = _str(j['last_post_at']),
      unread = j['unread'] == true;
  final int id;
  final String title;
  final bool pinned;
  final bool locked;
  final int postCount;
  final String author;
  final String lastPoster;
  final String lastPostAt;
  final bool unread;
}

class ForumPost {
  ForumPost.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      author = _str(j['author']),
      role = _str(j['author_role']),
      roleColor = _str(j['author_role_color']),
      level = _int(j['author_level']),
      html = _str(j['content_html']),
      content = j['content']?.toString(),
      likes = _int(j['likes']),
      liked = j['liked'] == true,
      first = j['first'] == true,
      own = j['own'] == true,
      reactions = {
        for (final e in ((j['reactions'] as Map?) ?? const {}).entries)
          e.key.toString(): (count: _int((e.value as Map)['count']), mine: (e.value as Map)['mine'] == true),
      },
      solution = j['solution'] == true,
      canEdit = j['can_edit'] == true,
      canDelete = j['can_delete'] == true,
      edited = j['edited'] == true,
      createdAt = _str(j['created_at']);
  final int id;
  final String author;
  final String role;
  final String roleColor;
  final int level;
  final String html;
  final String? content;
  int likes;
  bool liked;
  final bool first;
  final bool own;
  Map<String, ({int count, bool mine})> reactions;
  bool solution;
  final bool canEdit;
  final bool canDelete;
  final bool edited;
  final String createdAt;
}

class MoveTarget {
  MoveTarget.fromJson(Map<String, dynamic> j) : slug = _str(j['slug']), name = _str(j['name']), category = _str(j['category']);
  final String slug;
  final String name;
  final String category;
}

class Category {
  Category.fromJson(Map<String, dynamic> j)
    : slug = _str(j['slug']),
      name = _str(j['name']),
      depth = _int(j['depth']),
      count = _int(j['count']);
  final String slug;
  final String name;
  final int depth;
  final int count;
}

class ForumTopic {
  ForumTopic.fromJson(Map<String, dynamic> j, {required this.canReply, this.canModerate = false, this.moveTargets = const []})
    : id = _int(j['id']),
      title = _str(j['title']),
      locked = j['locked'] == true,
      pinned = j['pinned'] == true,
      subscribed = j['subscribed'] == true,
      canMarkSolution = j['can_mark_solution'] == true,
      posts = Paged.fromJson(j, ForumPost.fromJson);
  final bool pinned;
  final bool subscribed;
  final bool canMarkSolution;
  final bool canModerate;
  final List<MoveTarget> moveTargets;
  final int id;
  final String title;
  final bool locked;
  final Paged<ForumPost> posts;
  final bool canReply;
}

class HomeData {
  HomeData.fromJson(Map<String, dynamic> j)
    : latest = [for (final t in _maps(j['latest'])) TorrentSummary.fromJson(t)],
      exclusives = [for (final t in _maps(j['exclusives'])) TorrentSummary.fromJson(t)],
      unreadMessages = _int(j['unread_messages']),
      freeleechEvent = freeleechReason(j),
      conversations = [for (final c in _maps(j['conversations'])) Conversation.fromJson(c)];
  final String? freeleechEvent;
  final List<TorrentSummary> latest;
  final List<TorrentSummary> exclusives;
  final int unreadMessages;
  final List<Conversation> conversations;
}

/// Raison du freeleech global en cours (bandeau du site), ou null.
String? freeleechReason(Map<String, dynamic> j) {
  final e = j['freeleech_event'];
  if (e is! Map) return null;
  final reason = (e['reason'] ?? '').toString();
  return reason.isEmpty ? 'Freeleech' : reason;
}
