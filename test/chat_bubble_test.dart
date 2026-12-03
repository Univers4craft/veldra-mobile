import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:veldra_mobile/api/models.dart';
import 'package:veldra_mobile/theme.dart';
import 'package:veldra_mobile/widgets/chat_bubble.dart';

void main() {
  testWidgets('un message affiche les actions du site', (tester) async {
    var replied = false;
    final m = ChatMessage.fromJson({
      'id': 1,
      'user_id': 2,
      'author': 'Lou',
      'content': 'Salut @damien, tu as vu ?',
      'time': '10:00',
      'date': '03/12',
      'mine': false,
      'can_delete': true,
      'can_mute': true,
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Scaffold(
          body: ChatBubble(
            message: m,
            grouped: false,
            showDate: false,
            onLongPress: () {},
            me: 'damien',
            actions: ChatBubbleActions(
              onReply: () => replied = true,
              onQuote: () {},
              onReact: () {},
              onReport: () {},
              onMute: () {},
              onUnmute: () {},
              onDelete: () {},
            ),
          ),
        ),
      ),
    );

    for (final tip in ['Répondre à Lou', 'Citer', 'Réagir', 'Signaler', 'Réduire Lou au silence', 'Lever le silence', 'Supprimer']) {
      expect(find.byTooltip(tip), findsOneWidget, reason: tip);
    }
    await tester.tap(find.byTooltip('Répondre à Lou'));
    expect(replied, isTrue);
    expect(tester.takeException(), isNull);
  });
}
