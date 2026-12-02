import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:veldra_mobile/api/api_client.dart';
import 'package:veldra_mobile/api/api_exception.dart';
import 'package:veldra_mobile/api/chat_api.dart';

http.Response jsonResponse(Object body, int status) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  test('le jeton voyage dans Authorization, jamais dans l’URL', () async {
    late http.Request seen;
    final client = ApiClient(
      baseUrl: 'https://exemple.test',
      http_: MockClient((r) async {
        seen = r;
        return jsonResponse({'user': {}}, 200);
      }),
    )..token = 'veldra_m_abc';

    await client.get('/moi');

    expect(seen.url.toString(), 'https://exemple.test/api/mobile/v1/moi');
    expect(seen.headers['Authorization'], 'Bearer veldra_m_abc');
    expect(seen.headers['Accept'], 'application/json');
  });

  test('une erreur du site garde son message', () async {
    final client = ApiClient(
      baseUrl: 'https://exemple.test',
      http_: MockClient((_) async => jsonResponse(
            {'error': 'identifiants_incorrects', 'message': 'Identifiants incorrects.'},
            401,
          )),
    );

    expect(
      () => client.post('/connexion', {}),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'Identifiants incorrects.')
          .having((e) => e.sessionExpired, 'sessionExpired', false)),
    );
  });

  test('une session expirée prévient l’application', () async {
    var expired = false;
    final client = ApiClient(
      baseUrl: 'https://exemple.test',
      http_: MockClient((_) async => jsonResponse(
            {'error': 'session_invalide', 'message': 'Votre session a expiré.'},
            401,
          )),
    )..onSessionExpired = () => expired = true;

    await expectLater(client.get('/moi'), throwsA(isA<ApiException>()));
    expect(expired, isTrue);
  });

  test('erreur de validation : premier message lisible', () async {
    final client = ApiClient(
      baseUrl: 'https://exemple.test',
      http_: MockClient((_) async => jsonResponse(
            {'message': 'Données invalides.', 'errors': {'secret_code': ['Renseignez votre code secret.']}},
            422,
          )),
    );

    expect(
      () => client.post('/connexion', {}),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Données invalides.')),
    );
  });

  test('le chat lit messages, réactions et présents', () async {
    final client = ApiClient(
      baseUrl: 'https://exemple.test',
      http_: MockClient((r) async {
        expect(r.url.queryParameters['after'], '10');
        return jsonResponse({
          'messages': [
            {'id': 11, 'user_id': 2, 'author': 'Lou', 'content': 'Salut', 'time': '21:00', 'date': '02/12', 'mine': false},
          ],
          'existing': [10],
          'reactions': {'11': [{'emoji': '👍', 'count': 2, 'mine': true}]},
          'online': {'general': 4},
        }, 200);
      }),
    );

    final page = await ChatApi(client).messages('general', after: 10, visible: [10]);

    expect(page.messages.single.content, 'Salut');
    expect(page.existing, {10});
    expect(page.reactions[11]!.single.count, 2);
    expect(page.online['general'], 4);
  });
}
