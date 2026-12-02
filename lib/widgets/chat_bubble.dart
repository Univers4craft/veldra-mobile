import 'package:material_ui/material_ui.dart';

import '../api/models.dart';
import '../theme.dart';

/// Un message du chat. Appui long : réactions et actions.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.grouped,
    required this.showDate,
    required this.onLongPress,
    this.onReaction,
  });

  final ChatMessage message;
  final bool grouped;
  final bool showDate;
  final VoidCallback onLongPress;
  final void Function(String emoji)? onReaction;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final bubbleColor = m.mine ? VeldraColors.primary.withValues(alpha: 0.22) : VeldraColors.surfaceRaised;

    return Column(
      crossAxisAlignment: m.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        if (showDate)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(m.date, style: const TextStyle(color: VeldraColors.textMuted, fontSize: 12)),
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
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: m.staff ? VeldraColors.accent : VeldraColors.text,
                  ),
                ),
                if (m.staff && m.role.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: VeldraColors.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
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
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SelectableText(m.content, style: const TextStyle(fontSize: 15, height: 1.3)),
                const SizedBox(height: 2),
                Text(m.time, style: const TextStyle(fontSize: 11, color: VeldraColors.textMuted)),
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
      ],
    );
  }
}
