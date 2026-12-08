import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:veldra_mobile/api/admin_api.dart';
import 'package:veldra_mobile/api/api_client.dart';
import 'package:veldra_mobile/api/api_exception.dart';
import 'package:veldra_mobile/api/web_login_api.dart';
import 'package:veldra_mobile/screens/web_login_screen.dart';

http.Response jsonResponse(Object body, int status) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json; charset=utf-8'});

/// Ouvre [dialog] dans une appli minimale et renvoie ce qu'il retourne.
Future<Future<bool?>> openDialog(WidgetTester tester, Widget dialog) async {
  late Future<bool?> result;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => result = showDialog<bool>(context: context, builder: (_) => dialog),
          child: const Text('ouvrir'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  group('Administration : code TOTP', () {
    test('POST /admin/verifier envoie le code à 6 chiffres dans « code », sans espaces', () async {
      late http.Request seen;
      final api = AdminApi(
        ApiClient(
          baseUrl: 'https://exemple.test',
          http_: MockClient((r) async {
            seen = r;
            return jsonResponse({'elevated_until': '2026-12-08T10:30:00+01:00'}, 200);
          }),
        ),
      );

      await api.verify('123 456');

      expect(seen.method, 'POST');
      expect(seen.url.path, '/api/mobile/v1/admin/verifier');
      expect(jsonDecode(seen.body), {'code': '123456'});
      expect(jsonDecode(seen.body).containsKey('password'), isFalse);
    });

    test('403 totp_requis est reconnu', () async {
      final api = AdminApi(
        ApiClient(
          baseUrl: 'https://exemple.test',
          http_: MockClient((_) async => jsonResponse({'error': 'totp_requis', 'message': 'Activez la double authentification.'}, 403)),
        ),
      );

      await expectLater(api.verify('123456'), throwsA(predicate(totpRequired)));
      expect(totpRequired(ApiException(403, 'interdit', '')), isFalse);
      expect(totpRequired(ApiException(422, 'totp_requis', '')), isFalse);
    });

    test('format du code', () {
      expect(isTotpCode('123456'), isTrue);
      expect(isTotpCode('123 456'), isTrue);
      expect(isTotpCode('12345'), isFalse);
      expect(isTotpCode('1234567'), isFalse);
      expect(isTotpCode('motdepasse'), isFalse);
    });

    testWidgets('un code incomplet n’est pas envoyé', (tester) async {
      var calls = 0;
      await openDialog(tester, TotpCodeDialog(onSubmit: (_) async => calls++));

      await tester.enterText(find.byKey(const Key('totp-code')), '123');
      await tester.tap(find.text('Confirmer'));
      await tester.pumpAndSettle();

      expect(calls, 0);
      expect(find.textContaining('6 chiffres affichés'), findsOneWidget);
    });

    testWidgets('le champ n’accepte que 6 chiffres', (tester) async {
      await openDialog(tester, TotpCodeDialog(onSubmit: (_) async {}));
      await tester.enterText(find.byKey(const Key('totp-code')), '12a34567');
      await tester.pump();
      expect(tester.widget<TextField>(find.byKey(const Key('totp-code'))).controller!.text, '123456');
    });

    testWidgets('code accepté : la fenêtre se ferme avec true', (tester) async {
      String? sent;
      final result = await openDialog(tester, TotpCodeDialog(onSubmit: (c) async => sent = c));

      await tester.enterText(find.byKey(const Key('totp-code')), '654321');
      await tester.tap(find.text('Confirmer'));
      await tester.pumpAndSettle();

      expect(sent, '654321');
      expect(await result, isTrue);
    });

    testWidgets('code faux : message du site, on peut réessayer', (tester) async {
      await openDialog(
        tester,
        TotpCodeDialog(
          onSubmit: (_) async => throw ApiException(422, 'code_incorrect', 'Code incorrect ou déjà utilisé. Encore 4 essai(s).'),
        ),
      );

      await tester.enterText(find.byKey(const Key('totp-code')), '000000');
      await tester.tap(find.text('Confirmer'));
      await tester.pumpAndSettle();

      expect(find.text('Code incorrect ou déjà utilisé. Encore 4 essai(s).'), findsOneWidget);
      expect(find.text('Confirmer'), findsOneWidget);
    });

    testWidgets('totp_requis : explique comment activer la double authentification', (tester) async {
      final result = await openDialog(
        tester,
        TotpCodeDialog(onSubmit: (_) async => throw ApiException(403, 'totp_requis', 'Activez la double authentification.')),
      );

      await tester.enterText(find.byKey(const Key('totp-code')), '123456');
      await tester.tap(find.text('Confirmer'));
      await tester.pumpAndSettle();

      expect(find.text('Double authentification requise'), findsOneWidget);
      expect(find.textContaining('Paramètres → Sécurité → Double authentification'), findsOneWidget);
      await tester.tap(find.text('Compris'));
      await tester.pumpAndSettle();
      expect(await result, isFalse);
    });
  });

  group('Connexion au site par QR', () {
    test('reconnaît le QR « veldra-web: » et lui seul', () {
      expect(WebLoginApi.isWebLoginCode('veldra-web:abcDEF_-123'), isTrue);
      expect(WebLoginApi.isWebLoginCode('veldra-qr:abc'), isFalse);
      expect(WebLoginApi.isWebLoginCode('https://veldra.cc/'), isFalse);
      expect(WebLoginApi.isWebLoginCode('veldra-web:${'a' * 200}'), isFalse);
    });

    test('nombre : vide ou 2 chiffres', () {
      expect(WebLoginApi.isValidNumber(''), isTrue);
      expect(WebLoginApi.isValidNumber('07'), isTrue);
      expect(WebLoginApi.isValidNumber('7'), isFalse);
      expect(WebLoginApi.isValidNumber('123'), isFalse);
    });

    test('POST /connexion-web/approuver envoie code (préfixe compris) et number', () async {
      late http.Request seen;
      final api = WebLoginApi(
        ApiClient(
          baseUrl: 'https://exemple.test',
          http_: MockClient((r) async {
            seen = r;
            return jsonResponse({'approved': true}, 200);
          }),
        )..token = 'veldra_m_abc',
      );

      await api.approve('veldra-web:XYZ', '42');

      expect(seen.method, 'POST');
      expect(seen.url.path, '/api/mobile/v1/connexion-web/approuver');
      expect(seen.headers['Authorization'], 'Bearer veldra_m_abc');
      expect(jsonDecode(seen.body), {'code': 'veldra-web:XYZ', 'number': '42'});
    });

    testWidgets('confirmation : envoie le nombre saisi et se ferme avec true', (tester) async {
      String? number;
      final result = await openDialog(tester, WebLoginConfirmDialog(username: 'damien', onApprove: (n) async => number = n));

      expect(find.textContaining('« damien »'), findsOneWidget);
      expect(find.textContaining('N’approuvez que si'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('web-login-number')), '42');
      await tester.tap(find.text('Approuver'));
      await tester.pumpAndSettle();

      expect(number, '42');
      expect(await result, isTrue);
    });

    testWidgets('annuler n’envoie rien', (tester) async {
      var calls = 0;
      final result = await openDialog(tester, WebLoginConfirmDialog(username: 'damien', onApprove: (_) async => calls++));

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      expect(calls, 0);
      expect(await result, isFalse);
    });

    testWidgets('un seul chiffre est refusé avant l’envoi', (tester) async {
      var calls = 0;
      await openDialog(tester, WebLoginConfirmDialog(username: 'damien', onApprove: (_) async => calls++));

      await tester.enterText(find.byKey(const Key('web-login-number')), '4');
      await tester.tap(find.text('Approuver'));
      await tester.pumpAndSettle();

      expect(calls, 0);
      expect(find.textContaining('2 chiffres'), findsWidgets);
    });

    testWidgets('nombre faux ou code expiré : message du site, on peut corriger', (tester) async {
      await openDialog(
        tester,
        WebLoginConfirmDialog(
          username: 'damien',
          onApprove: (_) async => throw ApiException(
            422,
            'code_invalide',
            'Ce code a expiré, a déjà servi, ou le nombre saisi ne correspond pas à celui de la page.',
          ),
        ),
      );

      await tester.enterText(find.byKey(const Key('web-login-number')), '13');
      await tester.tap(find.text('Approuver'));
      await tester.pumpAndSettle();

      expect(find.textContaining('ne correspond pas'), findsOneWidget);
      expect(find.text('Approuver'), findsOneWidget);
    });

    testWidgets('fonction désactivée : message du site, plus de bouton Approuver', (tester) async {
      await openDialog(
        tester,
        WebLoginConfirmDialog(
          username: 'damien',
          onApprove: (_) async => throw ApiException(
            403,
            'fonction_desactivee',
            'Activez d’abord la connexion par téléphone dans Paramètres → Sécurité sur le site.',
          ),
        ),
      );

      await tester.enterText(find.byKey(const Key('web-login-number')), '42');
      await tester.tap(find.text('Approuver'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Activez d’abord la connexion par téléphone'), findsOneWidget);
      expect(find.text('Approuver'), findsNothing);
      expect(find.text('Fermer'), findsOneWidget);
    });
  });
}
