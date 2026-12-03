import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../notifications/notification_checker.dart';
import '../notifications/notification_prefs.dart';
import '../state/appearance_state.dart';
import '../state/session_state.dart';
import '../support/app_log.dart';
import '../theme.dart';
import '../update/update_dialog.dart';
import '../update/update_service.dart';
import '../widgets/adaptive.dart';
import '../widgets/common.dart';

/// Tous les réglages de l'application, réunis au même endroit.
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> with WidgetsBindingObserver {
  NotificationPrefs? _prefs;
  bool _remember = true;
  bool _biometric = false;
  bool _biometricAvailable = false;
  bool _hasCredentials = false;
  String? _version;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Au retour des réglages du téléphone, l'autorisation a pu changer.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  /// Chaque lecture a sa valeur de repli : un module du téléphone qui échoue
  /// (notifications, empreinte) ne doit jamais bloquer tout l'écran.
  Future<T> _safe<T>(Future<T> Function() read, T fallback, {Duration limit = const Duration(seconds: 5)}) async {
    try {
      return await read().timeout(limit);
    } catch (e, stack) {
      AppLog.add(e, stack);
      return fallback;
    }
  }

  Future<void> _load() async {
    final store = context.read<SessionState>().credentials;
    final update = context.read<UpdateService>();
    await _safe(NotificationChecker.syncWithSystem, null);
    final prefs = await NotificationPrefs.load();
    final remember = await _safe(store.remember, true);
    final biometric = await _safe(store.biometricEnabled, false);
    final available = await _safe(store.biometricAvailable, false);
    final saved = await _safe(store.hasCredentials, false);
    final version = await _safe<String?>(update.currentVersion, null);
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _remember = remember;
      _biometric = biometric;
      _biometricAvailable = available;
      _hasCredentials = saved;
      _version = version;
    });
  }

  bool get _background => !kIsWeb && Platform.isAndroid;

  /// Activer demande d'abord l'autorisation au téléphone ; refusée, le
  /// réglage reste désactivé et l'on explique où l'accorder.
  Future<bool> _ensurePermission() async {
    if (await _safe(NotificationChecker.permissionGranted, false)) return true;
    if (await _safe(NotificationChecker.requestPermission, false, limit: const Duration(minutes: 2)) ||
        await _safe(NotificationChecker.permissionGranted, false)) {
      return true;
    }
    if (mounted) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Notifications bloquées'),
          content: const Text(
            'Le téléphone n’autorise pas Veldra à afficher des notifications. '
            'Ouvrez Réglages → Applications → Veldra → Notifications, autorisez-les, puis réactivez-les ici.',
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Compris'))],
        ),
      );
    }
    return false;
  }

  Future<void> _setEnabled(bool v) async {
    if (v && !await _ensurePermission()) {
      setState(() {});
      return;
    }
    await _prefs!.setEnabled(v);
    await NotificationChecker.schedule();
    setState(() {});
  }

  Future<void> _setCategory(String key, bool v) async {
    if (v && !_prefs!.enabled) {
      if (!await _ensurePermission()) {
        setState(() {});
        return;
      }
      await _prefs!.setEnabled(true);
      await NotificationChecker.schedule();
    }
    await _prefs!.set(key, v);
    setState(() {});
  }

  Future<void> _setMinutes(int? v) async {
    if (v == null) return;
    await _prefs!.setMinutes(v);
    await NotificationChecker.schedule();
    setState(() {});
  }

  Future<void> _toggleBiometric(bool value) async {
    final store = context.read<SessionState>().credentials;
    if (value && !await store.authenticate('Activer la connexion par empreinte')) return;
    await store.setBiometric(value);
    await _load();
  }

  Future<void> _forgetCredentials() async {
    if (!await confirmAction(
      context,
      title: 'Effacer les identifiants ?',
      message: 'Ils devront être ressaisis à la prochaine connexion.',
    )) {
      return;
    }
    if (!mounted) return;
    await context.read<SessionState>().credentials.forget();
    await _load();
  }

  Future<void> _setRemember(bool v) async {
    await context.read<SessionState>().credentials.setRemember(v);
    await _load();
  }

  Future<void> _checkUpdate() async {
    final service = context.read<UpdateService>();
    setState(() => _checking = true);
    try {
      final update = await service.check();
      if (!mounted) return;
      if (update == null) {
        toast(context, 'Vous avez la dernière version.');
      } else {
        await showUpdateDialog(context, update, service);
      }
    } catch (_) {
      if (mounted) toast(context, 'Impossible de vérifier les mises à jour pour le moment.');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    final staff = context.watch<SessionState>().user?.staff ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: ReadableWidth(
        child: prefs == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _Title('Apparence'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Thème'),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(value: 'dark', label: Text('Sombre'), icon: Icon(Icons.dark_mode_outlined)),
                                ButtonSegment(value: 'light', label: Text('Clair'), icon: Icon(Icons.light_mode_outlined)),
                                ButtonSegment(value: 'system', label: Text('Auto'), icon: Icon(Icons.brightness_auto_outlined)),
                              ],
                              selected: {context.watch<AppearanceState>().theme},
                              onSelectionChanged: (v) => context.read<AppearanceState>().setTheme(v.first),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text('Taille du texte : ${(context.watch<AppearanceState>().textScale * 100).round()} %'),
                          Slider(
                            value: context.watch<AppearanceState>().textScale,
                            min: 0.85,
                            max: 1.4,
                            divisions: 11,
                            label: '${(context.watch<AppearanceState>().textScale * 100).round()} %',
                            onChanged: (v) => context.read<AppearanceState>().setTextScale(v),
                          ),
                          Text('Aperçu : le texte des messages et des fiches.', style: TextStyle(color: VeldraColors.textMuted)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Title('Notifications'),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: const Icon(Icons.notifications_outlined),
                          title: const Text('Notifications sur ce téléphone'),
                          subtitle: Text(
                            _background
                                ? 'Vérifiées en arrière-plan, directement auprès de ${Uri.parse(AppConfig.siteUrl).host}.'
                                : 'Vérifiées à l’ouverture de l’application.',
                          ),
                          value: prefs.enabled,
                          onChanged: _setEnabled,
                        ),
                        if (_background && prefs.enabled)
                          ListTile(
                            leading: const Icon(Icons.timer_outlined),
                            title: const Text('Fréquence'),
                            subtitle: const Text('15 minutes au minimum : c’est la limite fixée par Android.'),
                            trailing: DropdownButton<int>(
                              value: prefs.minutes,
                              items: const [
                                DropdownMenuItem(value: 15, child: Text('15 min')),
                                DropdownMenuItem(value: 30, child: Text('30 min')),
                                DropdownMenuItem(value: 60, child: Text('1 h')),
                                DropdownMenuItem(value: 180, child: Text('3 h')),
                              ],
                              onChanged: _setMinutes,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (prefs.enabled)
                    Card(
                      child: Column(
                        children: [
                          for (final e in NotificationPrefs.categories.entries)
                            if (staff || !e.key.startsWith('staff_'))
                              SwitchListTile(
                                title: Text(e.value.$1),
                                subtitle: Text(e.value.$2),
                                value: prefs.isOn(e.key),
                                onChanged: (v) => _setCategory(e.key, v),
                              ),
                          ListTile(
                            leading: const Icon(Icons.send_outlined),
                            title: const Text('Envoyer une notification de test'),
                            onTap: () async {
                              await NotificationChecker.requestPermission();
                              await NotificationChecker.test();
                            },
                          ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Text(
                      'Les sujets suivis se choisissent dans chaque sujet du forum (cloche en haut). '
                      'Aucun service tiers ne reçoit vos notifications.',
                      style: TextStyle(color: VeldraColors.textMuted, fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Title('Connexion et sécurité'),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: const Icon(Icons.login),
                          title: const Text('Se souvenir de moi'),
                          subtitle: const Text('Rester connecté après la fermeture de l’application.'),
                          value: _remember,
                          onChanged: _setRemember,
                        ),
                        SwitchListTile(
                          secondary: const Icon(Icons.fingerprint),
                          title: const Text('Empreinte'),
                          subtitle: Text(
                            _biometricAvailable
                                ? 'Déverrouiller l’application et se reconnecter avec l’empreinte.'
                                : 'Aucune empreinte configurée sur ce téléphone.',
                          ),
                          value: _biometric,
                          onChanged: _biometricAvailable ? _toggleBiometric : null,
                        ),
                        ListTile(
                          leading: const Icon(Icons.key_outlined),
                          title: const Text('Identifiants enregistrés'),
                          subtitle: Text(
                            _hasCredentials
                                ? 'Chiffrés sur ce téléphone.'
                                : 'Aucun. Cochez « Enregistrer mes identifiants » à la connexion.',
                          ),
                          trailing: _hasCredentials ? TextButton(onPressed: _forgetCredentials, child: const Text('Effacer')) : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Title('Application'),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.system_update_outlined),
                          title: const Text('Rechercher une mise à jour'),
                          subtitle: Text(_version == null ? '' : 'Version installée : $_version'),
                          trailing: _checking
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : null,
                          onTap: _checking ? null : _checkUpdate,
                        ),
                        ListTile(
                          leading: const Icon(Icons.public),
                          title: const Text('Site'),
                          subtitle: Text(Uri.parse(AppConfig.siteUrl).host),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: VeldraColors.accent)),
  );
}
