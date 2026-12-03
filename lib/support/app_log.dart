/// Journal des dernières erreurs de l'application, gardé en mémoire.
///
/// Il ne sert qu'à joindre un contexte technique à un rapport de bug, si la
/// personne le choisit. Rien n'est écrit sur le disque ni envoyé sans elle.
class AppLog {
  AppLog._();

  static const int _max = 40;
  static final List<String> _lines = [];

  static void add(Object error, [StackTrace? stack]) {
    final now = DateTime.now().toIso8601String().substring(11, 19);
    final trace = (stack?.toString() ?? '').split('\n').where((l) => l.trim().isNotEmpty).take(6).join('\n');
    _lines.add('[$now] $error${trace.isEmpty ? '' : '\n$trace'}');
    if (_lines.length > _max) _lines.removeAt(0);
  }

  static bool get isEmpty => _lines.isEmpty;

  /// Texte nettoyé : pas de jeton, de passkey, d'e-mail ni d'adresse IP.
  static String dump() => clean(_lines.join('\n'));

  static String clean(String text) => text
      .replaceAll(RegExp(r'veldra_[a-z]_[A-Za-z0-9_\-]+'), '[masqué]')
      .replaceAll(RegExp(r'Bearer\s+\S+', caseSensitive: false), 'Bearer [masqué]')
      .replaceAll(RegExp(r'\b[a-fA-F0-9]{32,}\b'), '[masqué]')
      .replaceAll(RegExp(r'[\w.%+\-]+@[\w.\-]+\.[A-Za-z]{2,}'), '[masqué]')
      .replaceAll(RegExp(r'\b(?:\d{1,3}\.){3}\d{1,3}\b'), '[masqué]')
      .replaceAllMapped(RegExp(r'(https?://[^\s?#]+)\?\S*'), (m) => '${m[1]}?[masqué]');
}
