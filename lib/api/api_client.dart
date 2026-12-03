import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../support/disk_cache.dart';
import 'api_exception.dart';

/// Client HTTP de l'API mobile.
///
/// Le jeton de session voyage uniquement dans l'en-tête `Authorization`.
/// Aucune règle métier n'est décidée ici : le site valide tout.
class ApiClient {
  ApiClient({http.Client? http_, String? baseUrl})
    : _http = http_ ?? http.Client(),
      _base = (baseUrl ?? AppConfig.siteUrl) + AppConfig.apiPrefix;

  final http.Client _http;
  final String _base;
  String? token;

  /// Appelé quand le site déclare la session expirée.
  void Function()? onSessionExpired;

  /// Appelé quand une réponse annonce des succès tout juste obtenus.
  void Function(List<String> names)? onAchievements;

  static const Duration _timeout = Duration(seconds: 20);

  /// Adresse complète d'une route de l'API.
  String url(String path) => _base + path;

  /// En-têtes d'authentification, pour les images chargées hors du client.
  Map<String, String> get authHeaders => {if (token != null) 'Authorization': 'Bearer $token'};

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) async {
    final uri = Uri.parse(_base + path).replace(queryParameters: query);
    final data = await _send(() => _http.get(uri, headers: _headers()));
    if (cacheable(path)) {
      unawaited(DiskCache.json.write(_cacheKey(path, query), Uint8List.fromList(utf8.encode(jsonEncode(data)))));
    }
    return data;
  }

  /// Listes qui s'affichent tout de suite à l'ouverture, depuis la dernière
  /// réponse connue. Ni les messages privés ni l'administration n'y entrent.
  static bool cacheable(String path) => const [
    '/accueil',
    '/torrents',
    '/categories',
    '/forum',
    '/chat/salons',
    '/jeux',
    '/favoris',
    '/roue',
    '/succes',
  ].any((p) => path == p || (p == '/forum' && path.startsWith('/forum/') && !path.contains('/sujets/')));

  String _cacheKey(String path, Map<String, String>? query) {
    final q = (query?.entries.toList() ?? [])..sort((a, b) => a.key.compareTo(b.key));
    return '$path?${q.map((e) => '${e.key}=${e.value}').join('&')}';
  }

  /// Dernière réponse connue d'une liste, sans réseau (null si aucune).
  Map<String, dynamic>? peek(String path, {Map<String, String>? query}) {
    final bytes = DiskCache.json.peek(_cacheKey(path, query));
    if (bytes == null) return null;
    try {
      final data = jsonDecode(utf8.decode(bytes));
      return data is Map<String, dynamic> ? data : null;
    } catch (_) {
      return null;
    }
  }

  /// Charge en mémoire les listes de l'accueil et des onglets, au démarrage.
  Future<void> warmCache() => DiskCache.json.warm([
    _cacheKey('/accueil', null),
    _cacheKey('/forum', null),
    _cacheKey('/chat/salons', null),
    _cacheKey('/categories', null),
    _cacheKey('/jeux', null),
    _cacheKey('/torrents', {'page': '1', 'tri': 'recent'}),
  ]);

  /// Fichier binaire (le `.torrent`), avec le nom proposé par le site.
  Future<({List<int> bytes, String filename})> download(String path) async {
    final http.Response response;
    try {
      response = await _http.get(Uri.parse(_base + path), headers: _headers()).timeout(_timeout);
    } on TimeoutException {
      throw ApiException(0, 'reseau', 'Le site ne répond pas. Vérifiez votre connexion.');
    } on SocketException {
      throw ApiException(0, 'reseau', 'Pas de connexion au site. Vérifiez votre réseau.');
    }
    if (response.statusCode != 200) {
      Map<String, dynamic> data = {};
      try {
        final d = jsonDecode(utf8.decode(response.bodyBytes));
        if (d is Map<String, dynamic>) data = d;
      } on FormatException {
        // Corps non JSON.
      }
      throw ApiException(response.statusCode, (data['error'] ?? '').toString(), _message(response.statusCode, data));
    }
    final disposition = response.headers['content-disposition'] ?? '';
    final match = RegExp(r'filename="([^"]+)"').firstMatch(disposition);
    final name = (match?.group(1) ?? 'veldra.torrent').replaceAll(RegExp(r'[/\\]'), '_');
    return (bytes: response.bodyBytes, filename: name);
  }

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) {
    final uri = Uri.parse(_base + path);
    return _send(() => _http.post(uri, headers: _headers(json: true), body: jsonEncode(body ?? <String, dynamic>{})));
  }

  Map<String, String> _headers({bool json = false}) => {
    'Accept': 'application/json',
    if (json) 'Content-Type': 'application/json; charset=utf-8',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() call) async {
    final http.Response response;
    try {
      response = await call().timeout(_timeout);
    } on TimeoutException {
      throw ApiException(0, 'reseau', 'Le site ne répond pas. Vérifiez votre connexion.');
    } on SocketException {
      throw ApiException(0, 'reseau', 'Pas de connexion au site. Vérifiez votre réseau.');
    } on http.ClientException {
      throw ApiException(0, 'reseau', 'Pas de connexion au site. Vérifiez votre réseau.');
    }

    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } on FormatException {
      // Réponse non JSON : page d'erreur d'un intermédiaire, par exemple.
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final won = data['achievements'];
      if (won is List && won.isNotEmpty && won.first is String) {
        onAchievements?.call([for (final n in won) n.toString()]);
      }
      return data;
    }

    // Partie refusée par le site (solde, choix invalide) : même format qu'un
    // résultat, avec `ok: false` et le message à afficher.
    if (response.statusCode == 422 && data['ok'] == false && data.containsKey('game')) {
      return data;
    }

    final error = ApiException(
      response.statusCode,
      (data['error'] ?? '').toString(),
      _message(response.statusCode, data),
      retryAfter: int.tryParse('${data['retry_after'] ?? ''}'),
    );

    if (error.sessionExpired) onSessionExpired?.call();

    throw error;
  }

  String _message(int status, Map<String, dynamic> data) {
    final message = data['message'] ?? data['error'];
    if (message is String && message.isNotEmpty && message != data['error']) {
      return message;
    }
    final errors = data['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
      return first.toString();
    }
    return switch (status) {
      401 => 'Votre session a expiré. Reconnectez-vous.',
      403 => 'Action non autorisée.',
      404 => 'Introuvable.',
      419 => 'Le site ne reconnaît pas encore l’application. Réessayez plus tard.',
      429 => 'Trop de requêtes : patientez un instant.',
      503 => 'Le site est en maintenance. Réessayez dans un moment.',
      _ => 'Erreur du site ($status).',
    };
  }
}
