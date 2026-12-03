import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

/// Cache sur le disque du téléphone, dans le dossier privé de l'application.
///
/// Il sert à ouvrir les écrans instantanément (la dernière version connue
/// s'affiche pendant que la nouvelle arrive) et à ne pas retélécharger les
/// affiches. Il est vidé à la déconnexion. Sur le web, il reste en mémoire.
class DiskCache {
  DiskCache._(this.folder, this.maxFiles);

  final String folder;
  final int maxFiles;
  final Map<String, Uint8List> _memory = {};
  Directory? _dir;
  bool _ready = false;

  static final json = DiskCache._('api', 80);
  static final images = DiskCache._('images', 400);

  Future<Directory?> _directory() async {
    if (_ready) return _dir;
    _ready = true;
    if (kIsWeb) return null;
    try {
      final base = await getApplicationCacheDirectory();
      _dir = await Directory('${base.path}/veldra-$folder').create(recursive: true);
      _trim();
    } catch (_) {
      _dir = null;
    }
    return _dir;
  }

  static String _name(String key) => sha256.convert(utf8.encode(key)).toString();

  Uint8List? peek(String key) => _memory[_name(key)];

  Future<Uint8List?> read(String key) async {
    final name = _name(key);
    final hit = _memory[name];
    if (hit != null) return hit;
    final dir = await _directory();
    if (dir == null) return null;
    final file = File('${dir.path}/$name');
    try {
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      _remember(name, bytes);
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String key, Uint8List bytes) async {
    final name = _name(key);
    _remember(name, bytes);
    final dir = await _directory();
    if (dir == null) return;
    try {
      await File('${dir.path}/$name').writeAsBytes(bytes, flush: false);
    } catch (_) {
      // Disque plein ou indisponible : le cache n'est qu'une commodité.
    }
  }

  /// Précharge en mémoire les entrées voulues, pour un affichage sans attente.
  Future<void> warm(Iterable<String> keys) async {
    for (final k in keys) {
      await read(k);
    }
  }

  Future<void> clear() async {
    _memory.clear();
    final dir = await _directory();
    if (dir == null) return;
    try {
      await for (final f in dir.list()) {
        await f.delete();
      }
    } catch (_) {}
  }

  void _remember(String name, Uint8List bytes) {
    _memory[name] = bytes;
    // Mémoire bornée : les plus anciennes entrées sortent d'abord.
    while (_memory.length > maxFiles ~/ 2) {
      _memory.remove(_memory.keys.first);
    }
  }

  /// Garde les fichiers les plus récents seulement.
  Future<void> _trim() async {
    final dir = _dir;
    if (dir == null) return;
    try {
      final files = await dir.list().where((e) => e is File).cast<File>().toList();
      if (files.length <= maxFiles) return;
      final dated = [for (final f in files) (f, (await f.stat()).modified)]..sort((a, b) => a.$2.compareTo(b.$2));
      for (final (f, _) in dated.take(files.length - maxFiles)) {
        await f.delete();
      }
    } catch (_) {}
  }
}
