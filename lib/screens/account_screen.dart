import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/models.dart';
import '../state/session_state.dart';
import '../theme.dart';
import '../update/update_dialog.dart';
import '../update/update_service.dart';
import '../widgets/format.dart';

/// Compte : statistiques, appareils connectés, déconnexion.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  List<MobileSession>? _sessions;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _loadSecurity();
    context.read<UpdateService>().currentVersion().then((v) {
      if (mounted) setState(() => _version = v);
    });
  }

  Future<void> _load() async {
    final session = context.read<SessionState>();
    try {
      await session.refreshProfile();
      final list = await session.sessions();
      if (mounted) {
        setState(() {
          _sessions = list;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _revoke(MobileSession s) async {
    try {
      await context.read<SessionState>().revoke(s.id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  String? _version;
  bool _checking = false;
  bool _biometric = false;
  bool _biometricAvailable = false;
  bool _hasCredentials = false;

  Future<void> _loadSecurity() async {
    final store = context.read<SessionState>().credentials;
    final enabled = await store.biometricEnabled();
    final available = await store.biometricAvailable();
    final saved = await store.hasCredentials();
    if (mounted) {
      setState(() {
        _biometric = enabled;
        _biometricAvailable = available;
        _hasCredentials = saved;
      });
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    final store = context.read<SessionState>().credentials;
    if (value && !await store.authenticate('Activer la connexion par empreinte')) return;
    await store.setBiometric(value);
    await _loadSecurity();
  }

  Future<void> _forgetCredentials() async {
    await context.read<SessionState>().credentials.forget();
    await _loadSecurity();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Identifiants effacés de ce téléphone.')));
  }

  Future<void> _checkUpdate() async {
    final service = context.read<UpdateService>();
    setState(() => _checking = true);
    try {
      final update = await service.check();
      if (!mounted) return;
      if (update == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vous avez la dernière version.')));
      } else {
        await showUpdateDialog(context, update, service);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Impossible de vérifier les mises à jour pour le moment.')));
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('Il faudra saisir à nouveau vos identifiants.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Déconnexion')),
        ],
      ),
    );
    if (ok == true && mounted) await context.read<SessionState>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionState>().user;

    return Scaffold(
      appBar: AppBar(title: const Text('Mon compte')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (user != null) _ProfileCard(user: user),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(_error!, style: const TextStyle(color: VeldraColors.danger)),
              ),
            const SizedBox(height: 20),
            Text('Appareils connectés', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_sessions == null && _error == null) const Center(child: CircularProgressIndicator()),
            for (final s in _sessions ?? const <MobileSession>[])
              Card(
                child: ListTile(
                  leading: Icon(s.current ? Icons.smartphone : Icons.devices_other),
                  title: Text(s.device + (s.current ? ' (cet appareil)' : '')),
                  subtitle: Text('Connecté le ${shortDate(s.createdAt)} · expire le ${shortDate(s.expiresAt)}'),
                  trailing: s.current
                      ? null
                      : IconButton(tooltip: 'Déconnecter cet appareil', icon: const Icon(Icons.logout), onPressed: () => _revoke(s)),
                ),
              ),
            const SizedBox(height: 20),
            Text('Sécurité de ce téléphone', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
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
                    subtitle: Text(_hasCredentials ? 'Pseudo, mot de passe et code chiffrés sur ce téléphone.' : 'Aucun.'),
                    trailing: _hasCredentials ? TextButton(onPressed: _forgetCredentials, child: const Text('Effacer')) : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.system_update_outlined),
                title: const Text('Rechercher une mise à jour'),
                subtitle: Text(_version == null ? '' : 'Version installée : $_version'),
                trailing: _checking ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : null,
                onTap: _checking ? null : _checkUpdate,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Se déconnecter'),
              style: OutlinedButton.styleFrom(foregroundColor: VeldraColors.danger, minimumSize: const Size.fromHeight(48)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user});
  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: VeldraColors.primary,
                  child: Text(
                    user.username.isEmpty ? '?' : user.username[0].toUpperCase(),
                    style: const TextStyle(fontSize: 22, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.username, style: Theme.of(context).textTheme.titleLarge),
                      Text('${user.roleLabel} · niveau ${user.level}', style: const TextStyle(color: VeldraColors.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _Stat(label: 'Ratio', value: user.ratio == null ? '∞' : user.ratio!.toStringAsFixed(2)),
                _Stat(label: 'Envoyé', value: formatBytes(user.uploaded)),
                _Stat(label: 'Reçu', value: formatBytes(user.downloaded)),
                _Stat(label: 'Points', value: formatPoints(user.bonusPoints), color: VeldraColors.gold),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: VeldraColors.surfaceRaised, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: VeldraColors.textMuted, fontSize: 12)),
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.w600, color: color ?? VeldraColors.text),
          ),
        ],
      ),
    );
  }
}
