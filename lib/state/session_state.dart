import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../api/models.dart';
import '../notifications/notification_checker.dart';
import '../notifications/notification_prefs.dart';
import '../support/disk_cache.dart';
import 'credential_store.dart';
import 'saved_accounts.dart';

/// État de connexion de l'application.
///
/// Le jeton est rangé dans le stockage chiffré du système (Keystore Android,
/// Trousseau iOS), seulement si « Se souvenir de moi » est coché. Le mot de
/// passe et le code secret ne sont conservés que si le membre le demande
/// (« Enregistrer mes identifiants »), dans ce même stockage chiffré.
///
/// Bouton « Switch » : d'autres comptes peuvent rester connectés, chacun avec
/// son propre jeton (voir [SavedAccounts]). Un seul est actif à la fois.
class SessionState extends ChangeNotifier {
  SessionState(
    this.client, {
    FlutterSecureStorage? storage,
    CredentialStore? credentials,
    SavedAccounts? accounts,
    ApiClient Function(String token)? clientFor,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       credentials = credentials ?? CredentialStore(),
       accounts = accounts ?? SavedAccounts(storage: storage),
       _clientFor = clientFor ?? ((token) => ApiClient()..token = token) {
    client.onSessionExpired = _expired;
  }

  final CredentialStore credentials;

  /// Comptes connectés en attente, hors compte actif.
  final SavedAccounts accounts;

  /// Client séparé pour parler au nom d'un compte en attente, sans toucher au
  /// jeton du compte actif pendant que l'écran charge encore ses données.
  final ApiClient Function(String token) _clientFor;

  bool _adding = false;

  /// Le formulaire de connexion sert à ajouter un compte (bouton « Switch ») :
  /// il peut être annulé pour revenir au compte précédent.
  bool get addingAccount => _adding;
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
        await accounts.load();
      } else {
        await _storage.delete(key: _tokenKey);
        await accounts.persist(remember: false);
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
    await _finishAdding();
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
    await _finishAdding();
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

  /// Déconnexion de tous les comptes du téléphone, comme sur le site.
  Future<void> logout() async {
    try {
      await client.post('/deconnexion');
    } catch (_) {
      // Même sans réseau, on oublie le jeton localement.
    }
    await _forget();
  }

  /// Gare le compte actif et affiche le formulaire pour en connecter un autre.
  Future<void> beginAddAccount() async {
    final user = _user;
    final token = client.token;
    if (user == null || token == null || !accounts.canAdd) return;

    _revokeAll(accounts.park(SavedAccount(id: user.id, username: user.username, token: token)));
    await accounts.persist(remember: await credentials.remember());
    await _clearAccountData();
    client.token = null;
    _user = null;
    _adding = true;
    notice = null;
    await _storage.delete(key: _tokenKey);
    notifyListeners();
  }

  /// Renonce à l'ajout : retour au compte qui était actif.
  Future<void> cancelAddAccount() async {
    _adding = false;
    final previous = accounts.items.isEmpty ? null : accounts.items.first;
    if (previous == null) {
      notifyListeners();
      return;
    }
    try {
      await switchTo(previous.id);
    } on ApiException catch (e) {
      notice = e.message;
      notifyListeners();
    }
  }

  /// Bascule vers un compte en attente, sans mot de passe.
  ///
  /// Le jeton du compte visé est d'abord vérifié auprès du site : s'il a
  /// expiré ou a été révoqué, le compte sort de la liste et il faut l'ajouter
  /// à nouveau. Le compte actif, lui, n'est pas touché tant que la bascule
  /// n'a pas réussi.
  Future<void> switchTo(int id) async {
    final target = accounts.items.where((a) => a.id == id).firstOrNull;
    if (target == null) return;

    final Map<String, dynamic> data;
    try {
      data = await _clientFor(target.token).get('/moi');
    } on ApiException catch (e) {
      if (e.status == 401) {
        accounts.take(id);
        await accounts.persist(remember: await credentials.remember());
        notifyListeners();
        throw ApiException(401, 'compte_deconnecte', 'La session de ${target.username} a expiré : ajoutez à nouveau ce compte.');
      }
      rethrow;
    }

    accounts.take(id);
    final current = _user;
    final token = client.token;
    if (current != null && token != null) {
      _revokeAll(accounts.park(SavedAccount(id: current.id, username: current.username, token: token)));
    }

    await _clearAccountData();
    client.token = target.token;
    _user = UserProfile.fromJson(Map<String, dynamic>.from(data['user'] as Map));
    _adding = false;
    _locked = false;
    notice = null;

    final remember = await credentials.remember();
    if (remember) await _storage.write(key: _tokenKey, value: client.token);
    await accounts.persist(remember: remember);
    notifyListeners();
  }

  /// Retire un compte en attente et ferme sa session sur le site.
  Future<void> removeAccount(int id) async {
    final removed = accounts.take(id);
    if (removed == null) return;
    _revokeAll([removed]);
    await accounts.persist(remember: await credentials.remember());
    notifyListeners();
  }

  /// Fin d'un ajout de compte : le nouveau compte ne doit pas rester aussi
  /// dans la liste d'attente (même compte ajouté deux fois).
  Future<void> _finishAdding() async {
    final user = _user;
    if (user != null) {
      final duplicate = accounts.take(user.id);
      if (duplicate != null) _revokeAll([duplicate]);
    }
    _adding = false;
    await accounts.persist(remember: await credentials.remember());
  }

  /// Ferme côté site les sessions de comptes qu'on oublie, sans attendre.
  void _revokeAll(List<SavedAccount> list) {
    for (final a in list) {
      _clientFor(a.token).post('/deconnexion').ignore();
    }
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
    _revokeAll(accounts.takeAll());
    await accounts.persist(remember: false);
    _adding = false;
    await _clearAccountData();
    client.token = null;
    _user = null;
    await _storage.delete(key: _tokenKey);
    notifyListeners();
  }

  /// Ce qui appartient au compte qui part : rien ne doit suivre le suivant.
  Future<void> _clearAccountData() async {
    // Plus de vérification en arrière-plan pour ce compte, et les repères
    // repartent de zéro pour le prochain.
    try {
      await NotificationChecker.cancel();
      await (await NotificationPrefs.load()).resetMarks();
      // Les listes et images en cache appartiennent au compte qui part.
      await DiskCache.json.clear();
      await DiskCache.images.clear();
    } catch (_) {
      // Sans incidence sur la déconnexion.
    }
  }

  String _deviceName() {
    if (kIsWeb) return 'Navigateur';
    if (Platform.isAndroid) return 'Application Android';
    if (Platform.isIOS) return 'Application iOS';
    return 'Application mobile';
  }
}
