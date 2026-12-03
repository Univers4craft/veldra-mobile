import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../config.dart';
import '../state/session_state.dart';
import '../theme.dart';
import '../update/update_dialog.dart';
import 'qr_login_screen.dart';

/// Connexion : pseudo, mot de passe et code secret, comme sur le site.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;
  bool _remember = true;
  bool _saveCredentials = false;
  bool _biometricLogin = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkForUpdateOnce(context);
    });
  }

  Future<void> _loadPreferences() async {
    final store = context.read<SessionState>().credentials;
    final remember = await store.remember();
    final saved = await store.hasCredentials();
    final name = await store.savedUsername();
    final biometric = saved && await store.biometricEnabled() && await store.biometricAvailable();
    if (!mounted) return;
    setState(() {
      _remember = remember;
      _saveCredentials = saved;
      _biometricLogin = biometric;
      if (name != null && _username.text.isEmpty) _username.text = name;
    });
  }

  Future<void> _loginWithBiometric() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<SessionState>().loginWithBiometric();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = context.read<SessionState>();
    // Ajout d'un compte : les préférences et les identifiants enregistrés
    // restent ceux du premier compte.
    final adding = session.addingAccount;
    try {
      await session.login(
        _username.text,
        _password.text,
        _code.text,
        remember: adding ? null : _remember,
        saveCredentials: adding ? null : _saveCredentials,
      );
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      // Les secrets ne restent pas en mémoire plus que nécessaire.
      _password.clear();
      _code.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final adding = session.addingAccount;
    final message = _error ?? session.notice;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Image.asset('assets/icone.png', height: 88),
                      const SizedBox(height: 16),
                      Text(
                        'Veldra',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        adding
                            ? 'Connectez un autre compte : vous pourrez ensuite passer de l’un à l’autre.'
                            : 'Connectez-vous avec vos identifiants du site.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: VeldraColors.textMuted),
                      ),
                      const SizedBox(height: 28),
                      TextFormField(
                        controller: _username,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        maxLength: 32,
                        decoration: const InputDecoration(labelText: 'Pseudo', prefixIcon: Icon(Icons.person_outline), counterText: ''),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Renseignez votre pseudo.' : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _password,
                        obscureText: !_showPassword,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Mot de passe',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _showPassword ? 'Masquer' : 'Afficher',
                            icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => setState(() => _showPassword = !_showPassword),
                          ),
                        ),
                        validator: (v) => (v ?? '').isEmpty ? 'Renseignez votre mot de passe.' : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _code,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]'))],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _busy ? null : _submit(),
                        decoration: const InputDecoration(
                          labelText: 'Code secret',
                          helperText: 'Le code à chiffres choisi à l’inscription.',
                          prefixIcon: Icon(Icons.pin_outlined),
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Renseignez votre code secret.' : null,
                      ),
                      const SizedBox(height: 6),
                      if (!adding) ...[
                        CheckboxListTile(
                          value: _remember,
                          onChanged: (v) => setState(() => _remember = v ?? true),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('Se souvenir de moi'),
                          subtitle: const Text('Rester connecté après la fermeture de l’application.'),
                        ),
                        CheckboxListTile(
                          value: _saveCredentials,
                          onChanged: (v) => setState(() => _saveCredentials = v ?? false),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('Enregistrer mes identifiants'),
                          subtitle: const Text('Pseudo, mot de passe et code, chiffrés sur ce téléphone.'),
                        ),
                      ],
                      if (message != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: VeldraColors.danger.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: VeldraColors.danger.withValues(alpha: 0.4)),
                          ),
                          child: Text(message, style: TextStyle(color: VeldraColors.text)),
                        ),
                      ],
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        child: _busy
                            ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                            : Text(adding ? 'Ajouter ce compte' : 'Se connecter', style: const TextStyle(fontSize: 16)),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const QrLoginScreen())),
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Scanner mon QR code'),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      ),
                      if (adding) ...[
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _busy ? null : () => context.read<SessionState>().cancelAddAccount(),
                          child: const Text('Annuler et revenir au compte précédent'),
                        ),
                      ],
                      if (_biometricLogin && !adding) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _loginWithBiometric,
                          icon: const Icon(Icons.fingerprint),
                          label: const Text('Se connecter avec l’empreinte'),
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Text(
                        Uri.parse(AppConfig.siteUrl).host,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: VeldraColors.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
