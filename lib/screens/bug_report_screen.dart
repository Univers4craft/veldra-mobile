import 'dart:io';
import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/rewards_api.dart';
import '../support/app_log.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Signaler un bug : le site crée l'issue sur le dépôt public de
/// l'application. Aucun jeton GitHub n'est dans l'application, et l'issue ne
/// contient ni pseudo ni donnée de compte.
class BugReportScreen extends StatefulWidget {
  const BugReportScreen({super.key});

  @override
  State<BugReportScreen> createState() => _BugReportScreenState();
}

class _BugReportScreenState extends State<BugReportScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _steps = TextEditingController();
  bool _withLog = true;
  bool _sending = false;
  bool? _enabled;
  String _version = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((p) {
      if (mounted) setState(() => _version = '${p.version} (${p.buildNumber})');
    });
    context.read<RewardsApi>().bugReportsEnabled().then(
      (v) {
        if (mounted) setState(() => _enabled = v);
      },
      onError: (_) {
        if (mounted) setState(() => _enabled = false);
      },
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _steps.dispose();
    super.dispose();
  }

  /// Écran : taille en points, orientation et pli (Galaxy Fold et autres).
  String _screen(BuildContext context) {
    final mq = MediaQuery.of(context);
    final folds = mq.displayFeatures.where((f) => f.type != DisplayFeatureType.cutout).map((f) => '${f.type.name} ${f.state.name}');
    return [
      '${mq.size.width.round()}×${mq.size.height.round()} dp',
      'x${mq.devicePixelRatio.toStringAsFixed(1)}',
      mq.orientation.name,
      ...folds,
    ].join(', ');
  }

  String get _platform => kIsWeb ? 'web' : '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';

  Future<void> _send() async {
    if (_title.text.trim().length < 5 || _description.text.trim().length < 10) {
      toast(context, 'Donnez un titre et décrivez le problème en quelques mots.');
      return;
    }
    setState(() => _sending = true);
    try {
      final message = await context.read<RewardsApi>().sendBugReport({
        'title': _title.text.trim(),
        'description': AppLog.clean(_description.text.trim()),
        'steps': AppLog.clean(_steps.text.trim()),
        'app_version': _version,
        'platform': _platform,
        'screen': _screen(context),
        if (_withLog && !AppLog.isEmpty) 'log': AppLog.dump(),
      });
      if (!mounted) return;
      toast(context, message);
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Signaler un bug')),
      body: enabled == null
          ? const Center(child: CircularProgressIndicator())
          : !enabled
          ? const EmptyState(icon: Icons.bug_report_outlined, text: 'Les rapports de bug ne sont pas activés sur le site pour le moment.')
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Le rapport devient une issue publique sur GitHub. Votre pseudo n’y figure pas ; adresses, jetons et passkeys sont masqués.',
                      style: TextStyle(color: VeldraColors.textMuted),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _title,
                      maxLength: 120,
                      decoration: const InputDecoration(labelText: 'Titre', hintText: 'Ex. : le chat se fige après 10 minutes'),
                    ),
                    TextField(
                      controller: _description,
                      maxLength: 4000,
                      minLines: 4,
                      maxLines: 10,
                      decoration: const InputDecoration(labelText: 'Que se passe-t-il ?', alignLabelWithHint: true),
                    ),
                    TextField(
                      controller: _steps,
                      maxLength: 2000,
                      minLines: 2,
                      maxLines: 6,
                      decoration: const InputDecoration(labelText: 'Étapes pour reproduire (facultatif)', alignLabelWithHint: true),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _withLog,
                      onChanged: (v) => setState(() => _withLog = v),
                      title: const Text('Joindre le journal technique'),
                      subtitle: Text(
                        AppLog.isEmpty ? 'Aucune erreur enregistrée depuis l’ouverture.' : 'Dernières erreurs de l’application, nettoyées.',
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Joint automatiquement : version $_version · $_platform · écran ${_screen(context)}',
                      style: TextStyle(color: VeldraColors.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _sending ? null : _send,
                      icon: _sending
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send_rounded),
                      label: const Text('Envoyer le rapport'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
