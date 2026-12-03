import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:veldra_mobile/api/api_client.dart';
import 'package:veldra_mobile/api/api_exception.dart';
import 'package:veldra_mobile/state/saved_accounts.dart';
import 'package:veldra_mobile/state/session_state.dart';

http.Response jsonResponse(Object body, int status) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json; charset=utf-8'});

/// Faux site : deux comptes, un jeton chacun ; `revoked` ferme une session.
class FakeSite {
  final revoked = <String>{};
  final users = {
    'jeton_a': {'id': 1, 'username': 'Alice'},
    'jeton_b': {'id': 2, 'username': 'Bruno'},
  };

  ApiClient client([String? token]) => ApiClient(baseUrl: 'https://exemple.test', http_: MockClient(_handle))..token = token;

  Future<http.Response> _handle(http.Request r) async {
    final token = (r.headers['Authorization'] ?? '').replaceFirst('Bearer ', '');
    if (r.url.path.endsWith('/connexion')) {
      final body = jsonDecode(r.body) as Map;
      final t = body['username'] == 'Alice' ? 'jeton_a' : 'jeton_b';
      revoked.remove(t);
      return jsonResponse({'token': t, 'user': users[t]}, 200);
    }
    if (revoked.contains(token) || !users.containsKey(token)) {
      return jsonResponse({'error': 'session_invalide'}, 401);
    }
    if (r.url.path.endsWith('/deconnexion')) {
      revoked.add(token);
      return jsonResponse({'ok': true}, 200);
    }
    return jsonResponse({'user': users[token]}, 200);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSite site;
  late SessionState session;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    site = FakeSite();
    session = SessionState(site.client(), clientFor: site.client);
    await session.login('Alice', 'phrase', '1234', remember: true);
  });

  test('ajouter un compte puis basculer sans mot de passe', () async {
    await session.beginAddAccount();
    expect(session.loggedIn, isFalse);
    expect(session.addingAccount, isTrue);

    await session.login('Bruno', 'phrase', '1234');
    expect(session.user?.username, 'Bruno');
    expect(session.addingAccount, isFalse);
    expect(session.accounts.items.map((a) => a.username), ['Alice']);

    await session.switchTo(1);
    expect(session.user?.username, 'Alice');
    expect(session.client.token, 'jeton_a');
    expect(session.accounts.items.map((a) => a.username), ['Bruno']);
  });

  test('annuler l’ajout revient au compte précédent', () async {
    await session.beginAddAccount();
    await session.cancelAddAccount();
    expect(session.user?.username, 'Alice');
    expect(session.accounts.isEmpty, isTrue);
  });

  test('un compte dont la session a expiré sort de la liste', () async {
    await session.beginAddAccount();
    await session.login('Bruno', 'phrase', '1234');
    site.revoked.add('jeton_a');

    await expectLater(session.switchTo(1), throwsA(isA<ApiException>()));
    expect(session.user?.username, 'Bruno');
    expect(session.accounts.isEmpty, isTrue);
  });

  test('les comptes en attente survivent au redémarrage', () async {
    await session.beginAddAccount();
    await session.login('Bruno', 'phrase', '1234');

    final relance = SessionState(site.client(), clientFor: site.client);
    await relance.restore();
    expect(relance.user?.username, 'Bruno');
    expect(relance.accounts.items.map((a) => a.username), ['Alice']);
  });

  test('la déconnexion ferme tous les comptes', () async {
    await session.beginAddAccount();
    await session.login('Bruno', 'phrase', '1234');
    await session.logout();
    await Future<void>.delayed(Duration.zero);

    expect(session.loggedIn, isFalse);
    expect(session.accounts.isEmpty, isTrue);
    expect(site.revoked, containsAll(['jeton_a', 'jeton_b']));
  });

  test('plafond de comptes', () {
    final list = SavedAccounts();
    for (var i = 1; i <= 6; i++) {
      list.park(SavedAccount(id: i, username: 'c$i', token: 't$i'));
    }
    expect(list.items.length, SavedAccounts.maxAccounts - 1);
    expect(list.items.first.id, 6);
    expect(list.canAdd, isFalse);
  });
}
