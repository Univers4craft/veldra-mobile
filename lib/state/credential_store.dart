import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Identifiants enregistrés et préférences de connexion.
///
/// Tout est rangé dans le stockage chiffré du système (Keystore Android,
/// Trousseau iOS), jamais dans un fichier en clair. Les identifiants ne sont
/// enregistrés que si le membre coche « Enregistrer mes identifiants », et
/// leur lecture pour une connexion automatique passe par l'empreinte quand
/// elle est activée.
class CredentialStore {
  CredentialStore({FlutterSecureStorage? storage, LocalAuthentication? auth})
    : _storage = storage ?? const FlutterSecureStorage(),
      _auth = auth ?? LocalAuthentication();

  static const _username = 'cred_username';
  static const _password = 'cred_password';
  static const _code = 'cred_code';
  static const _remember = 'pref_remember';
  static const _biometric = 'pref_biometric';

  final FlutterSecureStorage _storage;
  final LocalAuthentication _auth;

  Future<bool> remember() async => (await _storage.read(key: _remember)) != '0';

  Future<void> setRemember(bool value) => _storage.write(key: _remember, value: value ? '1' : '0');

  Future<bool> biometricEnabled() async => (await _storage.read(key: _biometric)) == '1';

  Future<void> setBiometric(bool value) => _storage.write(key: _biometric, value: value ? '1' : '0');

  Future<bool> hasCredentials() async => (await _storage.read(key: _password)) != null;

  Future<String?> savedUsername() => _storage.read(key: _username);

  Future<void> save(String username, String password, String code) async {
    await _storage.write(key: _username, value: username);
    await _storage.write(key: _password, value: password);
    await _storage.write(key: _code, value: code);
  }

  Future<({String username, String password, String code})?> read() async {
    final u = await _storage.read(key: _username);
    final p = await _storage.read(key: _password);
    final c = await _storage.read(key: _code);
    if (u == null || p == null || c == null) return null;
    return (username: u, password: p, code: c);
  }

  /// Oublie les secrets ; le pseudo reste pour pré-remplir le formulaire.
  Future<void> forget() async {
    await _storage.delete(key: _password);
    await _storage.delete(key: _code);
    await setBiometric(false);
  }

  /// Le téléphone sait-il vérifier une empreinte (ou le visage) ?
  Future<bool> biometricAvailable() async {
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  /// Demande l'empreinte ; false si refusée, annulée ou indisponible.
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
    } catch (_) {
      return false;
    }
  }
}
