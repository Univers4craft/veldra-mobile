/// Compte connecté, tel que le décrit `/moi`.
class UserProfile {
  UserProfile({
    required this.id,
    required this.username,
    required this.roleLabel,
    required this.level,
    required this.ratio,
    required this.uploaded,
    required this.downloaded,
    required this.bonusPoints,
    required this.restricted,
    required this.readOnly,
  });

  factory UserProfile.fromJson(Map<String, dynamic> j) {
    final role = j['role'];
    return UserProfile(
      id: (j['id'] as num?)?.toInt() ?? 0,
      username: (j['username'] ?? '').toString(),
      roleLabel: role is Map ? (role['label'] ?? '').toString() : '',
      level: (j['level'] as num?)?.toInt() ?? 0,
      ratio: (j['ratio'] as num?)?.toDouble(),
      uploaded: (j['uploaded'] as num?)?.toInt() ?? 0,
      downloaded: (j['downloaded'] as num?)?.toInt() ?? 0,
      bonusPoints: (j['bonus_points'] as num?)?.toDouble() ?? 0,
      restricted: j['restricted'] == true,
      readOnly: j['read_only'] == true,
    );
  }

  final int id;
  final String username;
  final String roleLabel;
  final int level;
  final double? ratio;
  final int uploaded;
  final int downloaded;
  final double bonusPoints;
  final bool restricted;
  final bool readOnly;
}

class ChatChannel {
  ChatChannel(this.slug, this.name);
  final String slug;
  final String name;
}

class ChatReaction {
  ChatReaction(this.emoji, this.count, this.mine);
  factory ChatReaction.fromJson(Map<String, dynamic> j) => ChatReaction(
        (j['emoji'] ?? '').toString(),
        (j['count'] as num?)?.toInt() ?? 0,
        j['mine'] == true,
      );
  final String emoji;
  final int count;
  final bool mine;
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.userId,
    required this.author,
    required this.content,
    required this.time,
    required this.date,
    required this.staff,
    required this.role,
    required this.mine,
    required this.canDelete,
    required this.canMute,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: (j['id'] as num).toInt(),
        userId: (j['user_id'] as num?)?.toInt() ?? 0,
        author: (j['author'] ?? '').toString(),
        content: (j['content'] ?? '').toString(),
        time: (j['time'] ?? '').toString(),
        date: (j['date'] ?? '').toString(),
        staff: j['staff'] == true,
        role: (j['role'] ?? '').toString(),
        mine: j['mine'] == true,
        canDelete: j['can_delete'] == true,
        canMute: j['can_mute'] == true,
      );

  final int id;
  final int userId;
  final String author;
  final String content;
  final String time;
  final String date;
  final bool staff;
  final String role;
  final bool mine;
  final bool canDelete;
  final bool canMute;
  List<ChatReaction> reactions = [];
}

class ChatInfo {
  ChatInfo({
    required this.channels,
    required this.me,
    required this.canPost,
    required this.canModerate,
    required this.mutedUntil,
    required this.reactions,
    required this.muteHours,
    required this.maxLength,
  });

  factory ChatInfo.fromJson(Map<String, dynamic> j) => ChatInfo(
        channels: [
          for (final c in (j['channels'] as List? ?? const []))
            ChatChannel((c['slug'] ?? '').toString(), (c['name'] ?? '').toString()),
        ],
        me: (j['me'] ?? '').toString(),
        canPost: j['can_post'] == true,
        canModerate: j['can_moderate'] == true,
        mutedUntil: j['muted_until']?.toString(),
        reactions: [for (final r in (j['reactions'] as List? ?? const [])) r.toString()],
        muteHours: [for (final h in (j['mute_hours'] as List? ?? const [])) (h as num).toInt()],
        maxLength: (j['max_length'] as num?)?.toInt() ?? 500,
      );

  final List<ChatChannel> channels;
  final String me;
  final bool canPost;
  final bool canModerate;
  final String? mutedUntil;
  final List<String> reactions;
  final List<int> muteHours;
  final int maxLength;
}

class MobileSession {
  MobileSession(this.id, this.device, this.createdAt, this.expiresAt, this.current);
  factory MobileSession.fromJson(Map<String, dynamic> j) => MobileSession(
        (j['id'] as num).toInt(),
        (j['device'] ?? '').toString(),
        (j['created_at'] ?? '').toString(),
        (j['expires_at'] ?? '').toString(),
        j['current'] == true,
      );
  final int id;
  final String device;
  final String createdAt;
  final String expiresAt;
  final bool current;
}
