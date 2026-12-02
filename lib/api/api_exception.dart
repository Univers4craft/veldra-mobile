/// Erreur renvoyée par le site, déjà formulée pour être affichée.
class ApiException implements Exception {
  ApiException(this.status, this.code, this.message, {this.retryAfter});

  final int status;
  final String code;
  final String message;
  final int? retryAfter;

  /// La session n'est plus valable : il faut se reconnecter.
  bool get sessionExpired => status == 401 && code.startsWith('session');

  @override
  String toString() => message;
}
