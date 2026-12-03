import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../notifications/notification_checker.dart';
import '../notifications/notification_prefs.dart';
import '../support/disk_cache.dart';
import 'credential_store.dart';

/// État de connexion de l'application.
///
/// Le jeton est rangé dans le stockage chiffré du système (Keystore Android,
/// Trousseau iOS), seulement si « Se souvenir de moi » est coché. Le mot de
/// passe et le code secret ne sont conservés que si le membre le demande
/// (« Enregistrer mes identifiants »), dans ce même stockage chiffré.
class SessionState extends ChangeNotifier {
  SessionState(this.client, {FlutterSecureStorage? storage, CredentialStore? credentials})
    : _storage = storage ?? const FlutterSecureStorage(),
      credentials = credentials ?? CredentialStore() {
    client.onSessionExpired = _expired;
  }

  final CredentialStore credentials;
  bool _locked = false;

  /// Identifiants tout juste enregistrés : proposer l'empreinte à l'accueil.
  bool offerBiometric = false;

  /// Session restaurée mais en attente de l'empreinte.
  bool get locked => _locked;

  static const _tokenKey = 'veldra_session';

  final ApiClient client;
  final FlutterSecureStorage _storage;

  bool _ready = false;
  UserProfile? _user;
  String? notice;

  bool get ready => _ready;
  bool get loggedIn => client.token != null;
  UserProfile? get user => _user;

  /// Relit le jeton enregistré au démarrage et vérifie qu'il vaut encore.
  Future<void> restore() async {
    try {
      if (await credentials.remember()) {
        client.token = await _storage.read(key: _tokenKey);
      } else {
        await _storage.delete(key: _tokenKey);
      }
      if (client.token != null) {
        _locked = await credentials.biometricEnabled();
        await refreshProfile();
      }
    } catch (_) {
      // Hors ligne : on garde le jeton, l'écran signalera l'erreur au besoin.
    } finally {
      _ready = true;
      notifyListeners();
    }
  }

  Future<void> login(String username, String password, String secretCode, {bool? remember, bool? saveCredentials}) async {
    final data = await client.post('/connexion', {
      'username': username.trim(),
      'password': password,
      'secret_code': secretCode.replaceAll(RegExp(r'\s'), ''),
      'device': _deviceName(),
    });

    client.token = data['token'] as String;

    if (remember != null) await credentials.setRemember(remember);
    if (await credentials.remember()) {
      await _storage.write(key: _tokenKey, value: client.token);
    } else {
      await _storage.delete(key: _tokenKey);
    }

    if (saveCredentials == true) {
      await credentials.save(username.trim(), password, secretCode.replaceAll(RegExp(r'\s'), ''));
      offerBiometric = !await credentials.biometricEnabled() && await credentials.biometricAvailable();
    } else if (saveCredentials == false) {
      await credentials.forget();
    }

    _locked = false;
    _user = UserProfile.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    notice = null;
    notifyListeners();
  }

  /// Pseudo du compte d'un QR code de connexion, sans le consommer.
  Future<String> previewQr(String code) async => ((await client.post('/connexion/qr/apercu', {'code': code}))['username'] ?? '').toString();

  /// Connexion par QR code : aucun identifiant n'est saisi ni enregistré.
  Future<void> loginWithQr(String code) async {
    final data = await client.post('/connexion/qr', {'code': code, 'device': _deviceName()});
    client.token = data['token'] as String;
    if (await credentials.remember()) {
      await _storage.write(key: _tokenKey, value: client.token);
    }
    _user = UserProfile.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    notice = null;
    _locked = false;
    notifyListeners();
  }

  /// Déverrouille une session restaurée, avec l'empreinte.
  Future<bool> unlock() async {
    final ok = await credentials.authenticate('Déverrouiller Veldra');
    if (ok) {
      _locked = false;
      notifyListeners();
    }
    return ok;
  }

  /// Connexion avec les identifiants enregistrés, après l'empreinte.
  Future<bool> loginWithBiometric() async {
    if (!await credentials.authenticate('Se connecter à Veldra')) return false;
    final saved = await credentials.read();
    if (saved == null) return false;
    await login(saved.username, saved.password, saved.code);
    return true;
  }

  Future<void> refreshProfile() async {
    final data = await client.get('/moi');
    _user = UserProfile.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await client.post('/deconnexion');
    } catch (_) {
      // Même sans réseau, on oublie le jeton localement.
    }
    await _forget();
  }

  Future<List<MobileSession>> sessions() async {
    final data = await client.get('/sessions');
    return [for (final s in (data['sessions'] as List? ?? const [])) MobileSession.fromJson(Map<String, dynamic>.from(s as Map))];
  }

  Future<void> revoke(int id) => client.post('/sessions/$id/revoquer');

  void _expired() {
    notice = 'Votre session a expiré. Reconnectez-vous.';
    _forget();
  }

  Future<void> _forget() async {
    // Plus de session : plus de vérification en arrière-plan, et les repères
    // repartent de zéro pour le prochain compte.
    try {
      await NotificationChecker.cancel();
      await (await NotificationPrefs.load()).resetMarks();
      // Les listes et images en cache appartiennent au compte qui part.
      await DiskCache.json.clear();
      await DiskCache.images.clear();
    } catch (_) {
      // Sans incidence sur la déconnexion.
    }
    client.token = null;
    _user = null;
    await _storage.delete(key: _tokenKey);
    notifyListeners();
  }

  String _deviceName() {
    if (kIsWeb) return 'Navigateur';
    if (Platform.isAndroid) return 'Application Android';
    if (Platform.isIOS) return 'Application iOS';
    return 'Application mobile';
  }
}
