import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Un compte connecté sur ce téléphone, en attente pendant qu'un autre sert.
class SavedAccount {
  const SavedAccount({required this.id, required this.username, required this.token});

  factory SavedAccount.fromJson(Map<String, dynamic> j) =>
      SavedAccount(id: (j['id'] as num?)?.toInt() ?? 0, username: (j['username'] ?? '').toString(), token: (j['token'] ?? '').toString());

  final int id;
  final String username;
  final String token;

  Map<String, dynamic> toJson() => {'id': id, 'username': username, 'token': token};
}

/// Comptes en attente du bouton « Switch ».
///
/// Chacun garde son propre jeton de session mobile : basculer ne renvoie
/// jamais de mot de passe au site. Les jetons sont rangés dans le stockage
/// chiffré du système, et seulement si « Se souvenir de moi » est coché ;
/// sinon ils ne vivent qu'en mémoire, comme le jeton du compte actif.
class SavedAccounts {
  SavedAccounts({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  /// Comptes connectés en même temps, l'actif compris (comme sur le site).
  static const maxAccounts = 5;

  static const _key = 'veldra_other_accounts';

  final FlutterSecureStorage _storage;
  final List<SavedAccount> _items = [];

  List<SavedAccount> get items => List.unmodifiable(_items);

  bool get isEmpty => _items.isEmpty;

  /// Encore de la place pour un compte de plus, l'actif compris ?
  bool get canAdd => _items.length + 1 < maxAccounts;

  Future<void> load() async {
    _items.clear();
    final raw = await _storage.read(key: _key);
    if (raw == null) return;
    try {
      for (final e in jsonDecode(raw) as List) {
        final a = SavedAccount.fromJson(Map<String, dynamic>.from(e as Map));
        if (a.token.isNotEmpty) _items.add(a);
      }
    } catch (_) {
      await _storage.delete(key: _key);
    }
  }

  /// Met un compte en tête de liste ; au-delà du plafond, le plus ancien sort.
  ///
  /// Retourne les comptes écartés, dont l'appelant doit fermer la session.
  List<SavedAccount> park(SavedAccount account) {
    _items.removeWhere((a) => a.id == account.id);
    _items.insert(0, account);
    final dropped = <SavedAccount>[];
    while (_items.length >= maxAccounts) {
      dropped.add(_items.removeLast());
    }
    return dropped;
  }

  SavedAccount? take(int id) {
    final i = _items.indexWhere((a) => a.id == id);
    return i < 0 ? null : _items.removeAt(i);
  }

  List<SavedAccount> takeAll() {
    final all = List<SavedAccount>.of(_items);
    _items.clear();
    return all;
  }

  Future<void> persist({required bool remember}) async {
    if (!remember || _items.isEmpty) {
      await _storage.delete(key: _key);
      return;
    }
    await _storage.write(key: _key, value: jsonEncode([for (final a in _items) a.toJson()]));
  }
}
