import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:veldra_mobile/api/api_client.dart';
import 'package:veldra_mobile/api/games_api.dart';

http.Response jsonResponse(Object body, int status) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  test('l’application n’envoie que le jeu et le choix', () async {
    late Map<String, dynamic> sent;
    final api = GamesApi(
      ApiClient(
        baseUrl: 'https://exemple.test',
        http_: MockClient((r) async {
          sent = jsonDecode(r.body) as Map<String, dynamic>;
          return jsonResponse({
            'ok': true,
            'message': 'gagné',
            'game': 'coinflip',
            'result': 'win',
            'reward': 18,
            'cost': 10,
            'data': {'side': 'pile', 'mobile_second_chance': true},
            'balance': 108,
          }, 200);
        }),
      ),
    );

    final r = await api.play('coinflip', 'pile');

    expect(sent, {'game': 'coinflip', 'choice': 'pile'});
    expect(r.secondChance, isTrue);
    expect(r.net, 8);
  });

  test('une partie refusée (422) devient un résultat lisible', () async {
    final api = GamesApi(
      ApiClient(
        baseUrl: 'https://exemple.test',
        http_: MockClient(
          (_) async => jsonResponse({
            'ok': false,
            'message': 'Solde insuffisant pour jouer.',
            'game': 'slots',
            'result': 'error',
            'reward': 0,
            'cost': 0,
            'data': {},
            'balance': 3,
          }, 422),
        ),
      ),
    );

    final r = await api.play('slots', '');

    expect(r.ok, isFalse);
    expect(r.message, 'Solde insuffisant pour jouer.');
  });

  test('le catalogue lit le bonus par jeu', () {
    final c = GamesCatalog.fromJson({
      'enabled': true,
      'balance': 2500,
      'categories': {'dice': 'Dés'},
      'games': [
        {'id': 'coinflip', 'name': 'Pile ou Face', 'cost': 10, 'category': 'dice'},
      ],
      'mobile_bonus': {
        'second_chance_percent': 10,
        'per_game': {'coinflip': 5},
      },
      'active': {'mines': null, 'tower': null},
    });

    expect(c.bonusPerGame['coinflip'], 5);
    expect(c.games.single.cost, 10);
    expect(c.activeMines, isNull);
  });
}
