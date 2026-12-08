import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/web_login_api.dart';
import '../state/session_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Connexion au site : scanne le QR code `veldra-web:…` affiché sur la page
/// de connexion du site (« Se connecter avec mon téléphone »), demande
/// confirmation, puis approuve la demande.
class WebLoginScreen extends StatefulWidget {
  const WebLoginScreen({super.key});

  @override
  State<WebLoginScreen> createState() => _WebLoginScreenState();
}

class _WebLoginScreenState extends State<WebLoginScreen> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    final values = capture.barcodes.map((b) => b.rawValue ?? '');
    final value = values.firstWhere(WebLoginApi.isWebLoginCode, orElse: () => '');
    if (value.isEmpty) {
      setState(
        () => _message = values.any((v) => v.startsWith('veldra-qr:'))
            ? 'Ce QR code sert à connecter l’application, pas le site. Sur le site, ouvrez la page de connexion puis « Se connecter avec mon téléphone ».'
            : 'Ce QR code n’est pas un code de connexion au site Veldra.',
      );
      return;
    }

    final session = context.read<SessionState>();
    final api = WebLoginApi(session.client);
    setState(() {
      _busy = true;
      _message = null;
    });
    await _controller.stop();
    if (!mounted) return;

    final approved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => WebLoginConfirmDialog(username: session.user?.username ?? '', onApprove: (number) => api.approve(value, number)),
    );
    if (!mounted) return;

    if (approved == true) {
      toast(context, 'Connexion approuvée : la page du site va s’ouvrir.');
      Navigator.of(context).pop();
      return;
    }
    setState(() => _busy = false);
    await _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Connexion au site')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                MobileScanner(controller: _controller, onDetect: _onDetect),
                Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    border: Border.all(color: VeldraColors.accent, width: 3),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                if (_busy) const CircularProgressIndicator(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              _message ??
                  'Sur la page de connexion du site, choisissez « Se connecter avec mon téléphone », '
                      'puis visez le QR code. Il ne sert qu’une fois et expire au bout de 2 minutes.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _message == null ? VeldraColors.textMuted : VeldraColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

/// Demande au membre de confirmer qu'il ouvre lui-même la session, et de
/// recopier le nombre à deux chiffres affiché sous le QR code.
///
/// Se ferme avec `true` quand le site a accepté, `false` si le membre annule.
/// Les refus du site (code expiré, nombre faux, fonction désactivée) restent
/// affichés dans la fenêtre.
class WebLoginConfirmDialog extends StatefulWidget {
  const WebLoginConfirmDialog({super.key, required this.username, required this.onApprove});

  final String username;
  final Future<void> Function(String number) onApprove;

  @override
  State<WebLoginConfirmDialog> createState() => _WebLoginConfirmDialogState();
}

class _WebLoginConfirmDialogState extends State<WebLoginConfirmDialog> {
  final _number = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _done = false;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _approve() async {
    final number = _number.text.trim();
    if (!WebLoginApi.isValidNumber(number)) {
      setState(() => _error = 'Saisissez les 2 chiffres affichés sous le QR code.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onApprove(number);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.sessionExpired) {
        Navigator.pop(context, false);
        return;
      }
      setState(() {
        _error = e.message;
        _busy = false;
        // Fonction désactivée sur le site : réessayer ne sert à rien.
        _done = e.code == 'fonction_desactivee';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final who = widget.username.isEmpty ? 'votre compte' : 'votre compte « ${widget.username} »';
    return AlertDialog(
      title: const Text('Ouvrir le site ?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Une page du site Veldra demande à se connecter sur $who.'),
          const SizedBox(height: 10),
          Text(
            'N’approuvez que si vous venez d’afficher vous-même ce QR code, sur votre propre écran. '
            'Si quelqu’un vous l’a envoyé ou montré, annulez : il ouvrirait votre compte.',
            style: TextStyle(color: VeldraColors.gold, fontSize: 13),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('web-login-number'),
            controller: _number,
            enabled: !_busy && !_done,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
            decoration: InputDecoration(
              labelText: 'Nombre affiché sur la page',
              helperText: 'Les 2 chiffres indiqués sous le QR code.',
              helperMaxLines: 2,
              errorText: _error,
              errorMaxLines: 4,
            ),
            onSubmitted: (_) => _busy || _done ? null : _approve(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(_done ? 'Fermer' : 'Annuler')),
        if (!_done)
          FilledButton(
            onPressed: _busy ? null : _approve,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Approuver'),
          ),
      ],
    );
  }
}
