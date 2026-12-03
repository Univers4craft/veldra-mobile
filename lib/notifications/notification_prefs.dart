import 'package:shared_preferences/shared_preferences.dart';

/// Réglages des alertes, gardés sur le téléphone seulement.
class NotificationPrefs {
  NotificationPrefs(this._p);

  static Future<NotificationPrefs> load() async => NotificationPrefs(await SharedPreferences.getInstance());

  final SharedPreferences _p;

  /// Catégories d'alertes, avec leur libellé et leur valeur par défaut.
  static const categories = <String, (String, String, bool)>{
    'messages': ('Messages privés', 'Nouveau message dans une conversation.', true),
    'mentions': ('Mentions', 'Quelqu’un vous cite dans le chat ou le forum.', true),
    'followed': ('Sujets suivis', 'Réponses dans les sujets que vous suivez, réponse acceptée.', true),
    'forum_all': ('Tout le forum', 'Chaque nouvelle question et chaque réponse du forum. Exclusif à l’application.', false),
    'torrents': ('Mes torrents', 'Publication validée ou refusée, commentaire, Hit & Run, essaim éteint.', true),
    'account': ('Mon compte', 'Points bonus, dons reçus, invitations, rappels du staff.', true),
    'staff_torrents': ('Torrents à valider', 'Pour l’équipe : la file de validation grandit.', true),
    'staff_reports': ('Signalements', 'Pour l’équipe : un nouveau signalement est ouvert.', true),
  };

  /// Type de notification du site → catégorie de l'application.
  static String categoryOf(String type) {
    if (type == 'forum.mention' || type == 'chat.mention') return 'mentions';
    if (type.startsWith('forum.')) return 'followed';
    if (type.startsWith('torrent.')) return type == 'torrent.submitted' ? 'staff_torrents' : 'torrents';
    if (type == 'report.submitted' || type == 'support.submitted') return 'staff_reports';
    return 'account';
  }

  bool get enabled => _p.getBool('notif.enabled') ?? true;
  Future<void> setEnabled(bool v) => _p.setBool('notif.enabled', v);

  bool isOn(String category) => _p.getBool('notif.$category') ?? (categories[category]?.$3 ?? true);
  Future<void> set(String category, bool v) => _p.setBool('notif.$category', v);

  /// Intervalle entre deux vérifications en arrière-plan (15 minutes au minimum, imposé par Android).
  int get minutes => _p.getInt('notif.minutes') ?? 15;
  Future<void> setMinutes(int v) => _p.setInt('notif.minutes', v);

  // Repères du dernier passage.
  String? get since => _p.getString('notif.since');
  Future<void> setSince(String v) => _p.setString('notif.since', v);
  int get forumAfter => _p.getInt('notif.forum_after') ?? 0;
  Future<void> setForumAfter(int v) => _p.setInt('notif.forum_after', v);
  String get conversationsSeen => _p.getString('notif.conversations') ?? '';
  Future<void> setConversationsSeen(String v) => _p.setString('notif.conversations', v);
  int get pendingTorrents => _p.getInt('notif.pending_torrents') ?? 0;
  Future<void> setPendingTorrents(int v) => _p.setInt('notif.pending_torrents', v);
  int get openReports => _p.getInt('notif.open_reports') ?? 0;
  Future<void> setOpenReports(int v) => _p.setInt('notif.open_reports', v);

  /// Oublie les repères (changement de compte, déconnexion).
  Future<void> resetMarks() async {
    for (final k in ['notif.since', 'notif.forum_after', 'notif.conversations', 'notif.pending_torrents', 'notif.open_reports']) {
      await _p.remove(k);
    }
  }
}
