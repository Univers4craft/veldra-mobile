import 'package:flutter_test/flutter_test.dart';
import 'package:veldra_mobile/navigation/site_links.dart';
import 'package:veldra_mobile/screens/account_screen.dart';
import 'package:veldra_mobile/screens/admin/admin_screens.dart';
import 'package:veldra_mobile/screens/forum_screen.dart';
import 'package:veldra_mobile/screens/hit_and_run_screen.dart';
import 'package:veldra_mobile/screens/messages_screen.dart';
import 'package:veldra_mobile/screens/notifications_screen.dart';
import 'package:veldra_mobile/screens/torrent_screen.dart';

void main() {
  test('chaque lien de notification ouvre son écran', () {
    expect(screenFor('/moderation/torrents'), isA<AdminTorrentsScreen>());
    expect(screenFor('/moderation/signalements'), isA<AdminReportsScreen>());
    expect((screenFor('/moderation/signalements/7') as AdminReportScreen).id, 7);
    expect((screenFor('/torrents/42#commentaire-3') as TorrentScreen).id, 42);
    expect((screenFor('/messages/9') as ConversationScreen).id, 9);
    expect((screenFor('/forum/sujets/12?page=2') as TopicScreen).id, 12);
    expect(screenFor('/parametres/hit-and-run'), isA<HitAndRunScreen>());
    expect(screenFor('/profil'), isA<AccountScreen>());
    expect(screenFor('/boutique'), isA<NotificationsScreen>());
  });

  test('une mention du chat ouvre le salon, pas un écran empilé', () {
    expect(screenFor('/#chat-general'), isNull);
  });
}
