/// Exception thrown when the server returns HTTP 401 (Unauthorized).
/// The access token is expired or invalid — the user must re-activate.
class AuthException implements Exception {
  final String message;
  AuthException([this.message = 'Session expirée ou invalide']);

  @override
  String toString() => message;
}
