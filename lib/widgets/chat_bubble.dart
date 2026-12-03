import 'package:material_ui/material_ui.dart';

import '../api/models.dart';
import '../theme.dart';

/// Actions visibles sous un message, comme les boutons du site.
class ChatBubbleActions {
  const ChatBubbleActions({this.onReply, this.onQuote, this.onReact, this.onReport, this.onMute, this.onUnmute, this.onDelete});

  final VoidCallback? onReply;
  final VoidCallback? onQuote;
  final VoidCallback? onReact;
  final VoidCallback? onReport;
  final VoidCallback? onMute;
  final VoidCallback? onUnmute;
  final VoidCallback? onDelete;
}

/// Un message du chat : auteur, texte (mentions en couleur), réactions et
/// barre d'actions. L'appui long ouvre aussi toutes les actions.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.grouped,
    required this.showDate,
    required this.onLongPress,
    this.onReaction,
    this.me = '',
    this.actions = const ChatBubbleActions(),
  });

  final ChatMessage message;
  final bool grouped;
  final bool showDate;
  final VoidCallback onLongPress;
  final void Function(String emoji)? onReaction;
  final String me;
  final ChatBubbleActions actions;

  static final _mention = RegExp(r'@([A-Za-z0-9_-]{2,32})');

  /// Texte avec les @mentions en couleur ; la sienne ressort davantage.
  TextSpan _text() {
    final spans = <TextSpan>[];
    var start = 0;
    for (final m in _mention.allMatches(message.content)) {
      if (m.start > start) spans.add(TextSpan(text: message.content.substring(start, m.start)));
      final mine = me.isNotEmpty && m.group(1)!.toLowerCase() == me.toLowerCase();
      spans.add(
        TextSpan(
          text: m.group(0),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: mine ? VeldraColors.gold : VeldraColors.accent,
            backgroundColor: mine ? VeldraColors.gold.withValues(alpha: 0.15) : null,
          ),
        ),
      );
      start = m.end;
    }
    if (start < message.content.length) spans.add(TextSpan(text: message.content.substring(start)));
    return TextSpan(
      style: TextStyle(fontSize: 15, height: 1.3, color: VeldraColors.text),
      children: spans,
    );
  }

  Widget _action(IconData icon, String tooltip, VoidCallback? onTap, {Color? color}) {
    if (onTap == null) return const SizedBox.shrink();
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          child: Icon(icon, size: 17, color: color ?? VeldraColors.textMuted),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = message;
    final bubbleColor = m.mine ? VeldraColors.primary.withValues(alpha: 0.22) : VeldraColors.surfaceRaised;
    final mentionsMe = !m.mine && me.isNotEmpty && m.content.toLowerCase().contains('@${me.toLowerCase()}');

    return Column(
      crossAxisAlignment: m.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        if (showDate)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(m.date, style: TextStyle(color: VeldraColors.textMuted, fontSize: 12)),
            ),
          ),
        if (!grouped && !m.mine)
          Padding(
            padding: const EdgeInsets.only(left: 6, top: 6, bottom: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  m.author,
                  style: TextStyle(fontWeight: FontWeight.w600, color: m.staff ? VeldraColors.accent : VeldraColors.text),
                ),
                if (m.staff && m.role.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: VeldraColors.accent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(6)),
                    child: Text(m.role, style: const TextStyle(fontSize: 11, color: VeldraColors.accent)),
                  ),
                ],
              ],
            ),
          ),
        GestureDetector(
          onLongPress: onLongPress,
          child: Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
            margin: const EdgeInsets.only(top: 3),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: BorderRadius.circular(14),
              border: mentionsMe ? Border.all(color: VeldraColors.gold.withValues(alpha: 0.6)) : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SelectableText.rich(_text()),
                const SizedBox(height: 2),
                Text(m.time, style: TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
              ],
            ),
          ),
        ),
        if (m.reactions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Wrap(
              spacing: 4,
              children: [
                for (final r in m.reactions)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onReaction == null ? null : () => onReaction!(r.emoji),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: r.mine ? VeldraColors.primary.withValues(alpha: 0.3) : VeldraColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VeldraColors.border),
                      ),
                      child: Text('${r.emoji} ${r.count}', style: const TextStyle(fontSize: 13)),
                    ),
                  ),
              ],
            ),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _action(Icons.reply, 'Répondre à ${m.author}', actions.onReply),
            _action(Icons.format_quote, 'Citer', actions.onQuote),
            _action(Icons.add_reaction_outlined, 'Réagir', actions.onReact),
            _action(Icons.flag_outlined, 'Signaler', actions.onReport),
            _action(Icons.volume_off_outlined, 'Réduire ${m.author} au silence', actions.onMute),
            _action(Icons.volume_up_outlined, 'Lever le silence', actions.onUnmute),
            _action(Icons.delete_outline, 'Supprimer', actions.onDelete, color: VeldraColors.danger),
          ],
        ),
      ],
    );
  }
}
