/// Réglages de compilation de l'application.
///
/// L'adresse du site peut être changée à la compilation, pour tester une
/// copie locale du site :
/// `flutter build apk --dart-define=VELDRA_URL=http://10.0.2.2:8080`
class AppConfig {
  AppConfig._();

  static const String siteUrl = String.fromEnvironment('VELDRA_URL', defaultValue: 'https://veldra.cc');

  static const String apiPrefix = '/api/mobile/v1';

  /// Dépôt public dont les versions (Releases) servent aux mises à jour.
  static const String updateRepository = 'Veldra-opensource/veldra-mobile';

  /// Intervalle de rafraîchissement du chat quand l'écran est visible.
  static const Duration chatPollInterval = Duration(seconds: 3);
}
