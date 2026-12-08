import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'api_client.dart';
import 'api_exception.dart';

/// Administration. Le serveur vérifie tout (permission, code de double
/// authentification ressaisi) : l'application ne fait qu'afficher ce qu'il
/// accepte de montrer.
class AdminApi {
  AdminApi(this._client);
  final ApiClient _client;

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) => _client.get('/admin$path', query: query);

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) => _client.post('/admin$path', body);

  /// Envoie le code à 6 chiffres de l'application d'authentification (TOTP).
  Future<void> verify(String code) => _client.post('/admin/verifier', {'code': normalizeTotp(code)});

  Future<void> lock() => _client.post('/admin/verrouiller');
}

/// Le serveur demande de ressaisir le code de double authentification (428).
bool needsElevation(Object e) => e is ApiException && e.status == 428;

/// Le compte n'a pas activé la double authentification sur le site (403).
bool totpRequired(Object e) => e is ApiException && e.status == 403 && e.code == 'totp_requis';

/// Code TOTP sans espaces (« 123 456 » → « 123456 »).
String normalizeTotp(String code) => code.replaceAll(RegExp(r'\s'), '');

/// Un code TOTP complet : exactement 6 chiffres.
bool isTotpCode(String code) => RegExp(r'^\d{6}$').hasMatch(normalizeTotp(code));

/// Explication affichée quand la double authentification n'est pas activée.
const totpRequiredHelp =
    'L’administration depuis le téléphone demande la double authentification. '
    'Activez-la sur le site : Paramètres → Sécurité → Double authentification, '
    'puis revenez ici avec le code à 6 chiffres de votre application d’authentification.';

/// Exécute une action d'administration ; si le code de double authentification
/// doit être ressaisi, le demande puis réessaie une fois.
Future<T?> adminCall<T>(BuildContext context, AdminApi api, Future<T> Function() action) async {
  try {
    return await action();
  } on ApiException catch (e) {
    if (!needsElevation(e) || !context.mounted) rethrow;
    final ok = await askTotpCode(context, api);
    if (!ok) return null;
    return action();
  }
}

/// Demande le code de double authentification ; true si le serveur l'a accepté.
Future<bool> askTotpCode(BuildContext context, AdminApi api) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => TotpCodeDialog(onSubmit: api.verify),
  );
  return ok == true;
}

/// Fenêtre de saisie du code TOTP. Se ferme avec `true` quand le serveur
/// accepte le code, `false` si le membre annule ou si la session est fermée.
class TotpCodeDialog extends StatefulWidget {
  const TotpCodeDialog({super.key, required this.onSubmit});

  final Future<void> Function(String code) onSubmit;

  @override
  State<TotpCodeDialog> createState() => _TotpCodeDialogState();
}

class _TotpCodeDialogState extends State<TotpCodeDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _notEnrolled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!isTotpCode(_controller.text)) {
      setState(() => _error = 'Saisissez les 6 chiffres affichés par votre application d’authentification.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_controller.text);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.sessionExpired) {
        Navigator.pop(context, false);
        return;
      }
      setState(() {
        _busy = false;
        if (totpRequired(e)) {
          _notEnrolled = true;
        } else {
          _error = e.message;
          _controller.clear();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_notEnrolled) {
      return AlertDialog(
        title: const Text('Double authentification requise'),
        content: const Text(totpRequiredHelp),
        actions: [FilledButton(onPressed: () => Navigator.pop(context, false), child: const Text('Compris'))],
      );
    }
    return AlertDialog(
      title: const Text('Double authentification'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pour administrer depuis le téléphone, saisissez le code à 6 chiffres de votre application '
            'd’authentification (Aegis, Google Authenticator, 2FAS…). L’accès reste ouvert 15 minutes.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('totp-code'),
            controller: _controller,
            autofocus: true,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            decoration: InputDecoration(labelText: 'Code à 6 chiffres', errorText: _error, errorMaxLines: 3),
            onSubmitted: (_) => _busy ? null : _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Annuler')),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Confirmer'),
        ),
      ],
    );
  }
}
