import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../config.dart';

/// Une version publiée plus récente que celle installée.
class AppUpdate {
  AppUpdate({required this.version, required this.notes, required this.apkUrl, required this.sha256});
  final String version;
  final String notes;
  final String? apkUrl;
  final String? sha256;
}

/// Recherche de mises à jour dans les versions publiées du dépôt GitHub.
///
/// L'APK n'est installé que si son empreinte SHA-256 correspond à celle du
/// fichier `SHA256SUMS` publié avec la version : un fichier altéré en route
/// est refusé. Android vérifie en plus que la signature est la même que celle
/// de l'application installée, et demande l'accord de l'utilisateur.
class UpdateService {
  UpdateService({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;

  Future<String> currentVersion() async => (await PackageInfo.fromPlatform()).version;

  /// La dernière version publiée si elle est plus récente, sinon null.
  Future<AppUpdate?> check() async {
    final response = await _http
        .get(
          Uri.parse('https://api.github.com/repos/${AppConfig.updateRepository}/releases/latest'),
          headers: {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) return null;

    final release = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final version = (release['tag_name'] ?? '').toString().replaceFirst(RegExp('^v'), '');

    if (!isNewer(version, await currentVersion())) return null;

    final assets = [for (final a in (release['assets'] as List? ?? const [])) Map<String, dynamic>.from(a as Map)];
    String? url(bool Function(String) match) {
      for (final a in assets) {
        if (match((a['name'] ?? '').toString())) return a['browser_download_url']?.toString();
      }
      return null;
    }

    String? apkName;
    for (final a in assets) {
      final name = (a['name'] ?? '').toString();
      if (name.endsWith('.apk')) apkName = name;
    }

    String? sha;
    final sumsUrl = url((n) => n == 'SHA256SUMS');
    if (apkName != null && sumsUrl != null) {
      final sums = await _http.get(Uri.parse(sumsUrl)).timeout(const Duration(seconds: 15));
      if (sums.statusCode == 200) sha = checksumFor(utf8.decode(sums.bodyBytes), apkName);
    }

    return AppUpdate(
      version: version,
      notes: (release['body'] ?? '').toString(),
      apkUrl: apkName == null ? null : url((n) => n == apkName),
      sha256: sha,
    );
  }

  bool get canInstall => !kIsWeb && Platform.isAndroid;

  /// « 1.10.0 » est plus récent que « 1.9.3 » ; les suffixes sont ignorés.
  static bool isNewer(String candidate, String current) {
    List<int> parts(String v) => [for (final p in v.split(RegExp(r'[.+-]')).take(3)) int.tryParse(p) ?? 0];
    final a = parts(candidate);
    final b = parts(current);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  /// Empreinte d'un fichier dans un `SHA256SUMS` (format de `sha256sum`).
  static String? checksumFor(String sums, String file) {
    for (final line in const LineSplitter().convert(sums)) {
      final m = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+)$').firstMatch(line.trim());
      if (m != null && m.group(2) == file) return m.group(1)!.toLowerCase();
    }
    return null;
  }
}
