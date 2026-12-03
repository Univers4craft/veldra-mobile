import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:workmanager/workmanager.dart';

import '../api/api_client.dart';
import '../navigation/site_links.dart';
import 'notification_prefs.dart';

const _task = 'veldra-notifications';
const _tokenKey = 'veldra_session';

final _plugin = FlutterLocalNotificationsPlugin();
bool _initialized = false;

/// Point d'entrée de la vérification en arrière-plan (Android, WorkManager).
@pragma('vm:entry-point')
void notificationDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      await NotificationChecker.check();
    } catch (_) {
      // Une vérification ratée n'est pas grave : la suivante rattrapera.
    }
    return true;
  });
}

/// Vérifie ce qui est nouveau sur le site et l'annonce par des notifications
/// locales. Aucun service tiers : le téléphone interroge veldra.cc lui-même.
class NotificationChecker {
  NotificationChecker._();

  static Future<void> _init() async {
    if (_initialized || kIsWeb) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      // Toucher une notification ouvre l'écran concerné.
      onDidReceiveNotificationResponse: (r) => openSiteLink(r.payload),
    );
    _initialized = true;
  }

  /// Retire du téléphone les notifications de ce qu'on vient d'ouvrir
  /// (une conversation, un sujet, la file de validation…). Le site, lui,
  /// les a déjà marquées lues.
  static Future<void> dismissFor(String link) async {
    if (kIsWeb) return;
    try {
      await _init();
      for (final n in await _plugin.getActiveNotifications()) {
        final path = (n.payload ?? '').split('#').first.split('?').first;
        if (n.id != null && path.isNotEmpty && (path == link || path.startsWith('$link/'))) {
          await _plugin.cancel(id: n.id!, tag: n.tag);
        }
      }
    } catch (_) {
      // Sans incidence : la notification restera simplement affichée.
    }
  }

  /// Au démarrage : si l'application a été ouverte en touchant une
  /// notification, son écran s'ouvrira dès que l'accueil sera prêt.
  static Future<void> handleLaunch() async {
    if (kIsWeb) return;
    try {
      await _init();
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) openSiteLink(launch!.notificationResponse?.payload);
    } catch (_) {
      // Sans incidence : l'application s'ouvre simplement sur l'accueil.
    }
  }

  /// Demande l'autorisation d'afficher des notifications (Android 13+, iOS).
  static Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    await _init();
    if (Platform.isAndroid) {
      return await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    }
    if (Platform.isIOS) {
      return await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return false;
  }

  /// Le système autorise-t-il les notifications de l'application ?
  static Future<bool> permissionGranted() async {
    if (kIsWeb) return false;
    await _init();
    if (Platform.isAndroid) {
      return await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.areNotificationsEnabled() ??
          false;
    }
    if (Platform.isIOS) {
      final p = await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.checkPermissions();
      return p?.isEnabled ?? false;
    }
    return false;
  }

  /// Aligne le réglage sur l'autorisation du système : sans elle, les
  /// notifications sont affichées comme désactivées (rien ne partirait).
  static Future<void> syncWithSystem() async {
    final prefs = await NotificationPrefs.load();
    if (prefs.enabled && !await permissionGranted()) {
      await prefs.setEnabled(false);
      await schedule();
    }
  }

  /// (Re)programme la vérification périodique selon les réglages.
  static Future<void> schedule() async {
    if (kIsWeb || !Platform.isAndroid) return;
    final prefs = await NotificationPrefs.load();
    await Workmanager().initialize(notificationDispatcher);
    if (!prefs.enabled) {
      await Workmanager().cancelByUniqueName(_task);
      return;
    }
    await Workmanager().registerPeriodicTask(
      _task,
      _task,
      frequency: Duration(minutes: prefs.minutes < 15 ? 15 : prefs.minutes),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  }

  static Future<void> cancel() async {
    if (kIsWeb || !Platform.isAndroid) return;
    await Workmanager().initialize(notificationDispatcher);
    await Workmanager().cancelByUniqueName(_task);
  }

  /// Une notification de démonstration, depuis les réglages.
  static Future<void> test() async {
    await _init();
    await _show(0, 'Veldra', 'Les notifications fonctionnent.', 'compte');
  }

  /// Interroge le site et affiche ce qui est nouveau ; renvoie la réponse
  /// (pour les pastilles de l'application), ou null sans session.
  static Future<Map<String, dynamic>?> check({String? token}) async {
    final prefs = await NotificationPrefs.load();
    token ??= await const FlutterSecureStorage().read(key: _tokenKey);
    if (token == null) return null;

    final client = ApiClient()..token = token;
    final first = prefs.since == null;
    final data = await client.get(
      '/notifications/nouvelles',
      query: {
        if (prefs.since != null) 'depuis': prefs.since!,
        'forum_apres': '${prefs.forumAfter}',
        if (prefs.isOn('forum_all')) 'forum_tout': '1',
      },
    );

    // Désactivées : on garde les repères à jour sans rien afficher.
    final show = prefs.enabled;
    await _init();
    var id = DateTime.now().millisecondsSinceEpoch.remainder(100000) * 10;

    if (!first && show) {
      for (final n in (data['notifications'] as List? ?? const [])) {
        final m = Map<String, dynamic>.from(n as Map);
        final category = NotificationPrefs.categoryOf((m['type'] ?? '').toString());
        if (prefs.isOn(category)) await _show(id++, 'Veldra', (m['title'] ?? '').toString(), category, link: m['url']?.toString());
      }
    }

    // Conversations : alerte quand la dernière activité d'une conversation
    // non lue a changé depuis le passage précédent.
    final seen = Map<String, dynamic>.from(prefs.conversationsSeen.isEmpty ? {} : jsonDecode(prefs.conversationsSeen) as Map);
    final now = <String, String>{};
    for (final c in (data['conversations'] as List? ?? const [])) {
      final m = Map<String, dynamic>.from(c as Map);
      final key = '${m['id']}';
      final at = (m['last_message_at'] ?? '').toString();
      now[key] = at;
      if (!first && show && seen[key] != at && prefs.isOn('messages')) {
        final who = (m['partners'] ?? '').toString();
        await _show(id++, who.isEmpty ? 'Nouveau message' : who, (m['preview'] ?? '').toString(), 'messages', link: '/messages/$key');
      }
    }
    await prefs.setConversationsSeen(jsonEncode(now));

    final staff = data['staff'];
    if (staff is Map) {
      final pending = (staff['pending_torrents'] as num?)?.toInt() ?? 0;
      final reports = (staff['open_reports'] as num?)?.toInt() ?? 0;
      if (!first && show && pending > prefs.pendingTorrents && prefs.isOn('staff_torrents')) {
        await _show(id++, 'Modération', '$pending torrent${pending > 1 ? 's' : ''} à valider.', 'staff', link: '/moderation/torrents');
      }
      if (!first && show && reports > prefs.openReports && prefs.isOn('staff_reports')) {
        await _show(
          id++,
          'Modération',
          '$reports signalement${reports > 1 ? 's' : ''} ouvert${reports > 1 ? 's' : ''}.',
          'staff',
          link: '/moderation/signalements',
        );
      }
      await prefs.setPendingTorrents(pending);
      await prefs.setOpenReports(reports);
    }

    final posts = [for (final p in (data['forum'] as List? ?? const [])) Map<String, dynamic>.from(p as Map)];
    if (show && posts.isNotEmpty && prefs.isOn('forum_all')) {
      if (posts.length == 1) {
        final p = posts.first;
        await _show(
          id++,
          p['new_topic'] == true ? 'Nouveau sujet · ${p['forum']}' : 'Forum · ${p['topic_title']}',
          p['new_topic'] == true ? '${p['author']} : ${p['topic_title']}' : '${p['author']} a répondu.',
          'forum',
          link: '/forum/sujets/${p['topic_id']}',
        );
      } else {
        await _show(
          id++,
          'Forum',
          '${posts.length} nouveaux messages, dont « ${posts.first['topic_title']} ».',
          'forum',
          link: '/forum/sujets/${posts.first['topic_id']}',
        );
      }
    }

    await prefs.setSince((data['server_time'] ?? '').toString());
    await prefs.setForumAfter((data['latest_post_id'] as num?)?.toInt() ?? prefs.forumAfter);
    return data;
  }

  static const _channels = {
    'messages': ('Messages privés', Importance.high),
    'mentions': ('Mentions', Importance.high),
    'followed': ('Sujets suivis', Importance.defaultImportance),
    'forum': ('Tout le forum', Importance.low),
    'torrents': ('Mes torrents', Importance.defaultImportance),
    'compte': ('Mon compte', Importance.defaultImportance),
    'account': ('Mon compte', Importance.defaultImportance),
    'staff': ('Modération', Importance.high),
    'staff_torrents': ('Modération', Importance.high),
    'staff_reports': ('Modération', Importance.high),
  };

  static Future<void> _show(int id, String title, String body, String channel, {String? link}) async {
    if (kIsWeb) return;
    final (name, importance) = _channels[channel] ?? ('Veldra', Importance.defaultImportance);
    final channelId = 'veldra_${name.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '_')}';
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      payload: link,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          name,
          importance: importance,
          priority: importance == Importance.high ? Priority.high : Priority.defaultPriority,
          color: const Color(0xFF4F7CFF),
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }
}
