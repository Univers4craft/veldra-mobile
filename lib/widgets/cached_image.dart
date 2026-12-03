import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../support/disk_cache.dart';

/// Image du site gardée sur le téléphone : une affiche déjà vue s'affiche
/// sans attendre ni retélécharger.
class CachedImage extends StatefulWidget {
  const CachedImage({super.key, required this.url, this.headers = const {}, this.fit = BoxFit.cover, this.width, this.height, this.error});

  final String url;
  final Map<String, String> headers;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? error;

  /// Téléchargements en cours, partagés entre les widgets qui montrent la même image.
  static final Map<String, Future<Uint8List?>> _pending = {};

  static Future<Uint8List?> load(String url, Map<String, String> headers) async {
    final cached = await DiskCache.images.read(url);
    if (cached != null) return cached;
    return _pending[url] ??= () async {
      try {
        final r = await http.get(Uri.parse(url), headers: headers).timeout(const Duration(seconds: 20));
        if (r.statusCode != 200 || r.bodyBytes.isEmpty) return null;
        await DiskCache.images.write(url, r.bodyBytes);
        return r.bodyBytes;
      } catch (_) {
        return null;
      } finally {
        _pending.remove(url);
      }
    }();
  }

  @override
  State<CachedImage> createState() => _CachedImageState();
}

class _CachedImageState extends State<CachedImage> {
  Uint8List? _bytes;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(CachedImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _bytes = null;
      _failed = false;
      _start();
    }
  }

  void _start() {
    _bytes = DiskCache.images.peek(widget.url);
    if (_bytes != null) return;
    CachedImage.load(widget.url, widget.headers).then((b) {
      if (!mounted) return;
      setState(() {
        _bytes = b;
        _failed = b == null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = _bytes;
    if (b != null) {
      return Image.memory(
        b,
        fit: widget.fit,
        width: widget.width,
        height: widget.height,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => widget.error ?? const SizedBox.shrink(),
      );
    }
    if (_failed) return widget.error ?? const SizedBox.shrink();
    return SizedBox(width: widget.width, height: widget.height);
  }
}
