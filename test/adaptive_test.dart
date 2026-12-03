import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:veldra_mobile/support/app_log.dart';
import 'package:veldra_mobile/widgets/adaptive.dart';

Widget _pane(Size size, List<DisplayFeature> features) => MediaQuery(
  data: MediaQueryData(size: size, displayFeatures: features),
  child: const Directionality(
    textDirection: TextDirection.ltr,
    child: TwoPane(first: SizedBox(key: Key('a')), second: SizedBox(key: Key('b'))),
  ),
);

void main() {
  testWidgets('deux volets : largeur fixe sans pli', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_pane(const Size(1000, 800), const []));
    expect(tester.getSize(find.byKey(const Key('a'))).width, 360);
  });

  testWidgets('pliant ouvert en livre : la séparation suit le pli', (tester) async {
    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _pane(const Size(900, 800), const [
        DisplayFeature(bounds: Rect.fromLTWH(440, 0, 20, 800), type: DisplayFeatureType.hinge, state: DisplayFeatureState.postureHalfOpened),
      ]),
    );
    expect(tester.getSize(find.byKey(const Key('a'))).width, 440);
    expect(tester.getTopLeft(find.byKey(const Key('b'))).dx, 460);
  });

  test('journal : jetons, passkeys, IP et e-mails masqués', () {
    final t = AppLog.clean('Bearer veldra_m_abc123 a@b.fr 10.0.0.1 0123456789abcdef0123456789abcdef https://veldra.cc/rss?passkey=x');
    for (final secret in ['veldra_m_abc123', 'a@b.fr', '10.0.0.1', '0123456789abcdef', 'passkey=x']) {
      expect(t.contains(secret), isFalse, reason: secret);
    }
  });
}
