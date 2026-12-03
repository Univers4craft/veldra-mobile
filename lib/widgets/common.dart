import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Contenu HTML produit par le site (déjà assaini côté serveur).
class SiteHtml extends StatelessWidget {
  const SiteHtml(this.html, {super.key});
  final String html;

  @override
  Widget build(BuildContext context) {
    return HtmlWidget(
      html,
      textStyle: TextStyle(fontSize: 15, height: 1.4, color: VeldraColors.text),
      // Les images du site exigent une session : elles ne sont pas chargées
      // depuis le contenu, seulement signalées.
      customWidgetBuilder: (element) => element.localName == 'img'
          ? Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.image_outlined, size: 18, color: VeldraColors.textMuted),
                  SizedBox(width: 6),
                  Text('Image (visible sur le site)', style: TextStyle(color: VeldraColors.textMuted, fontSize: 13)),
                ],
              ),
            )
          : null,
    );
  }
}

/// Message d'erreur avec bouton « Réessayer ».
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 48, color: VeldraColors.textMuted),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: VeldraColors.textMuted),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: VeldraColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Petite pastille colorée (freeleech, exclusif, résolution…).
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color = VeldraColors.primary});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(6)),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Zone de saisie avec bouton d'envoi, pour les réponses.
class ReplyBar extends StatefulWidget {
  const ReplyBar({super.key, required this.hint, required this.onSend, this.maxLength = 20000});
  final String hint;
  final Future<bool> Function(String text) onSend;
  final int maxLength;

  @override
  State<ReplyBar> createState() => ReplyBarState();
}

class ReplyBarState extends State<ReplyBar> {
  /// Ajoute du texte (une citation) à la saisie en cours.
  void insert(String text) {
    _controller.text = _controller.text + text;
    _controller.selection = TextSelection.collapsed(offset: _controller.text.length);
  }

  final _controller = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    final ok = await widget.onSend(text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    // Placée en bas d'écran (bottomNavigationBar), la barre n'est pas
    // remontée par Scaffold quand le clavier s'ouvre : on la décale
    // nous-mêmes de la hauteur du clavier. Dans le corps d'un écran, le
    // Scaffold a déjà retiré cette hauteur et le décalage vaut zéro.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        top: false,
        bottom: keyboard == 0,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          decoration: BoxDecoration(
            color: VeldraColors.surface,
            border: Border(top: BorderSide(color: VeldraColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: widget.maxLength,
                  decoration: InputDecoration(hintText: widget.hint, counterText: '', isDense: true),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                tooltip: 'Envoyer',
                onPressed: _busy ? null : _send,
                icon: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// Demande un texte (réponse, motif…) ; null si annulé ou vide.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String hint = '',
  String action = 'Valider',
  String initial = '',
  int maxLines = 6,
}) async {
  final controller = TextEditingController(text: initial);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        minLines: 1,
        maxLines: maxLines,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
      ],
    ),
  );
  final text = controller.text.trim();
  controller.dispose();
  return ok == true && text.isNotEmpty ? text : null;
}

/// Confirmation d'une action qui ne se défait pas.
Future<bool> confirmAction(BuildContext context, {required String title, String message = '', String action = 'Confirmer'}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: message.isEmpty ? null : Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
      ],
    ),
  );
  return ok == true;
}

/// Bandeau du freeleech global, comme sur le site.
class FreeleechBanner extends StatelessWidget {
  const FreeleechBanner({super.key, required this.event});
  final ValueListenable<String?> event;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: event,
      builder: (_, reason, _) => reason == null
          ? const SizedBox.shrink()
          : Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: VeldraColors.success.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: VeldraColors.success.withValues(alpha: 0.4)),
              ),
              child: Text('🎉 $reason : tous les téléchargements sont gratuits.', style: const TextStyle(color: VeldraColors.success)),
            ),
    );
  }
}

/// Signaler un contenu au staff, avec les motifs du site.
Future<void> reportContent(
  BuildContext context,
  Future<Map<String, String>> Function() reasons,
  Future<String> Function(String reason, String details) send,
) async {
  Map<String, String> list;
  try {
    list = await reasons();
  } catch (_) {
    list = {'other': 'Autre'};
  }
  if (!context.mounted) return;
  String reason = list.keys.first;
  final details = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: const Text('Signaler au staff'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioGroup<String>(
              groupValue: reason,
              onChanged: (v) => setState(() => reason = v ?? reason),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final e in list.entries)
                    RadioListTile<String>(contentPadding: EdgeInsets.zero, dense: true, value: e.key, title: Text(e.value)),
                ],
              ),
            ),
            TextField(
              controller: details,
              maxLength: 1000,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Précisions (facultatif)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Signaler')),
        ],
      ),
    ),
  );
  final text = details.text.trim();
  details.dispose();
  if (ok != true || !context.mounted) return;
  String message;
  try {
    message = await send(reason, text);
  } on Exception catch (e) {
    message = e.toString();
  }
  if (context.mounted) toast(context, message);
}
