import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../api/models.dart';

/// État de connexion de l'application.
///
/// Le jeton est rangé dans le stockage chiffré du système (Keystore Android,
/// Trousseau iOS). Ni le mot de passe ni le code secret ne sont jamais
/// conservés : ils ne servent qu'à la requête de connexion.
class SessionState extends ChangeNotifier {
  SessionState(this.client, {FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage() {
    client.onSessionExpired = _expired;
  }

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
      client.token = await _storage.read(key: _tokenKey);
      if (client.token != null) {
        await refreshProfile();
      }
    } catch (_) {
      // Hors ligne : on garde le jeton, l'écran signalera l'erreur au besoin.
    } finally {
      _ready = true;
      notifyListeners();
    }
  }

  Future<void> login(String username, String password, String secretCode) async {
    final data = await client.post('/connexion', {
      'username': username.trim(),
      'password': password,
      'secret_code': secretCode.replaceAll(RegExp(r'\s'), ''),
      'device': _deviceName(),
    });

    client.token = data['token'] as String;
    await _storage.write(key: _tokenKey, value: client.token);
    _user = UserProfile.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    notice = null;
    notifyListeners();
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
    return [
      for (final s in (data['sessions'] as List? ?? const []))
        MobileSession.fromJson(Map<String, dynamic>.from(s as Map)),
    ];
  }

  Future<void> revoke(int id) => client.post('/sessions/$id/revoquer');

  void _expired() {
    notice = 'Votre session a expiré. Reconnectez-vous.';
    _forget();
  }

  Future<void> _forget() async {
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
