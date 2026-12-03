import 'package:material_ui/material_ui.dart';

import 'api_client.dart';
import 'api_exception.dart';

/// Administration. Le serveur vérifie tout (permission, code secret ressaisi) :
/// l'application ne fait qu'afficher ce qu'il accepte de montrer.
class AdminApi {
  AdminApi(this._client);
  final ApiClient _client;

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) => _client.get('/admin$path', query: query);

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) => _client.post('/admin$path', body);

  Future<void> verify(String code) => _client.post('/admin/verifier', {'code': code});

  Future<void> lock() => _client.post('/admin/verrouiller');
}

/// Le serveur demande de ressaisir le code secret (428).
bool needsElevation(Object e) => e is ApiException && e.status == 428;

/// Exécute une action d'administration ; si le code secret doit être
/// ressaisi, le demande puis réessaie une fois.
Future<T?> adminCall<T>(BuildContext context, AdminApi api, Future<T> Function() action) async {
  try {
    return await action();
  } on ApiException catch (e) {
    if (!needsElevation(e) || !context.mounted) rethrow;
    final ok = await askSecretCode(context, api);
    if (!ok) return null;
    return action();
  }
}

/// Demande le code secret ; true si le serveur l'a accepté.
Future<bool> askSecretCode(BuildContext context, AdminApi api) async {
  final controller = TextEditingController();
  String? error;
  var busy = false;

  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        title: const Text('Code secret'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pour administrer depuis le téléphone, confirmez votre code secret. L’accès reste ouvert 15 minutes.'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Code secret', errorText: error),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(dialog, false), child: const Text('Annuler')),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    setState(() {
                      busy = true;
                      error = null;
                    });
                    try {
                      await api.verify(controller.text);
                      if (dialog.mounted) Navigator.pop(dialog, true);
                    } on ApiException catch (e) {
                      if (e.sessionExpired) {
                        if (dialog.mounted) Navigator.pop(dialog, false);
                        return;
                      }
                      setState(() {
                        error = e.message;
                        busy = false;
                      });
                    }
                  },
            child: const Text('Confirmer'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return ok == true;
}
