import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:veldra_mobile/theme.dart';
import 'package:veldra_mobile/widgets/common.dart';

Widget _screen({required bool inBody}) {
  final bar = ReplyBar(hint: 'Votre réponse…', onSend: (_) async => true);
  return MediaQuery(
    data: const MediaQueryData(size: Size(400, 800), viewInsets: EdgeInsets.only(bottom: 300)),
    child: MaterialApp(
      theme: buildTheme(Brightness.dark),
      home: Scaffold(
        body: inBody ? Column(children: [const Expanded(child: SizedBox()), bar]) : const SizedBox(),
        bottomNavigationBar: inBody ? null : bar,
      ),
    ),
  );
}

void main() {
  for (final inBody in [false, true]) {
    testWidgets('clavier ouvert : la zone de saisie reste au-dessus (${inBody ? 'corps' : 'bas d’écran'})', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_screen(inBody: inBody));
      final bottom = tester.getBottomLeft(find.byType(TextField)).dy;
      expect(bottom, lessThanOrEqualTo(500), reason: 'le clavier commence à 500');
      expect(bottom, greaterThan(400), reason: 'collée au clavier, sans grand vide');
    });
  }
}
