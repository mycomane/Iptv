enum RelayStatus { connecting, streaming, interrupted, refused }

/// Petit serveur local entre le fournisseur et mpv : il rouvre la connexion
/// quand elle coupe, sans que mpv s'en aperçoive.
abstract interface class Relay {
  /// Adresse à donner à mpv.
  Uri get uri;

  /// Octets reçus du fournisseur depuis le début.
  int get receivedBytes;

  /// Nombre de fois où le flux a été rouvert.
  int get reconnections;

  set onStatus(void Function(RelayStatus status, int? httpCode) listener);

  /// Libère la connexion au fournisseur, mais laisse mpv finir sa réserve.
  void stopReceiving();

  /// Coupe tout, tout de suite.
  Future<void> close();
}
