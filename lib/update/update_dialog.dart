import 'package:material_ui/material_ui.dart';
import 'package:ota_update/ota_update.dart';
import 'package:provider/provider.dart';

import '../theme.dart';
import 'update_service.dart';

bool _checkedThisLaunch = false;

/// Vérifie une fois par lancement, depuis le premier écran affiché
/// (connexion ou accueil) : pas besoin d'être connecté pour être prévenu.
Future<void> checkForUpdateOnce(BuildContext context) async {
  if (_checkedThisLaunch) return;
  _checkedThisLaunch = true;
  final service = context.read<UpdateService>();
  try {
    final update = await service.check();
    if (update != null && context.mounted) await showUpdateDialog(context, update, service);
  } catch (_) {
    // Vérification facultative : une erreur réseau ne gêne pas l'utilisation.
  }
}

/// Propose une mise à jour, puis la télécharge et lance l'installation.
Future<void> showUpdateDialog(BuildContext context, AppUpdate update, UpdateService service) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(update: update, service: service),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.update, required this.service});
  final AppUpdate update;
  final UpdateService service;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  String? _status;
  bool _running = false;

  void _install() {
    final u = widget.update;
    if (u.apkUrl == null || u.sha256 == null) {
      setState(() => _status = 'Cette version ne contient pas de fichier installable vérifié.');
      return;
    }
    setState(() {
      _running = true;
      _progress = 0;
      _status = 'Téléchargement…';
    });
    try {
      OtaUpdate()
          .execute(u.apkUrl!, destinationFilename: 'veldra-${u.version}.apk', sha256checksum: u.sha256)
          .listen(
            (event) {
              if (!mounted) return;
              setState(() {
                switch (event.status) {
                  case OtaStatus.DOWNLOADING:
                    _progress = (double.tryParse(event.value ?? '') ?? 0) / 100;
                    _status = 'Téléchargement… ${event.value ?? 0} %';
                  case OtaStatus.INSTALLING || OtaStatus.INSTALLATION_DONE:
                    _progress = 1;
                    _status = 'Installation : confirmez sur l’écran d’Android.';
                    _running = false;
                  case OtaStatus.CHECKSUM_ERROR:
                    _status = 'Le fichier téléchargé ne correspond pas à l’empreinte publiée : installation annulée.';
                    _running = false;
                  case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
                    _status = 'Autorisez Veldra à installer des applications (réglages Android), puis réessayez.';
                    _running = false;
                  default:
                    _status = 'La mise à jour a échoué. Réessayez plus tard.';
                    _running = false;
                }
              });
            },
            onError: (Object _) {
              if (mounted) {
                setState(() {
                  _status = 'La mise à jour a échoué. Réessayez plus tard.';
                  _running = false;
                });
              }
            },
          );
    } on OtaUpdateException {
      setState(() {
        _status = 'La mise à jour a échoué. Réessayez plus tard.';
        _running = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.update;
    final notes = u.notes.trim();
    return AlertDialog(
      title: Text('Version ${u.version} disponible'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (notes.isNotEmpty) Text(notes, style: const TextStyle(color: VeldraColors.textMuted)),
            if (!widget.service.canInstall)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Sur iPhone, réinstallez la nouvelle IPA avec votre outil d’installation habituel.'),
              ),
            if (_progress != null) ...[const SizedBox(height: 16), LinearProgressIndicator(value: _progress)],
            if (_status != null) ...[const SizedBox(height: 10), Text(_status!)],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _running ? null : () => Navigator.of(context).pop(), child: const Text('Plus tard')),
        if (widget.service.canInstall) FilledButton(onPressed: _running ? null : _install, child: const Text('Mettre à jour')),
      ],
    );
  }
}
