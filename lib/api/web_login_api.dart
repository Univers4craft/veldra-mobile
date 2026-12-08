import 'api_client.dart';

/// Connexion au site confirmée depuis l'application.
///
/// La page de connexion du site affiche un QR code `veldra-web:…` (et, si le
/// site l'exige, un nombre à deux chiffres). L'application, déjà connectée,
/// l'approuve : le navigateur qui l'a affiché ouvre alors la session.
class WebLoginApi {
  WebLoginApi(this._client);
  final ApiClient _client;

  /// Préfixe du contenu du QR code affiché par le site.
  static const prefix = 'veldra-web:';

  /// Longueur maximale acceptée par le site pour le contenu du QR code.
  static const maxLength = 128;

  /// Le contenu scanné est-il un QR code de connexion au site ?
  static bool isWebLoginCode(String value) => value.startsWith(prefix) && value.length <= maxLength;

  /// Nombre saisi valable : vide (le site ne l'exige pas encore) ou deux chiffres.
  static bool isValidNumber(String number) => number.isEmpty || RegExp(r'^\d{2}$').hasMatch(number);

  /// Approuve la demande. Le contenu du QR est envoyé tel quel, préfixe compris.
  Future<void> approve(String code, String number) => _client.post('/connexion-web/approuver', {'code': code, 'number': number.trim()});
}
