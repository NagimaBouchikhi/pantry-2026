import 'package:dio/dio.dart';

/// Ce qui peut empêcher une requête d'aboutir.
///
/// Une panne réseau n'a rien d'exceptionnel : c'est un cas de fonctionnement
/// ordinaire, qui mérite d'être nommé plutôt que laissé sous la forme d'une
/// `DioException` que l'interface n'a aucun moyen d'interpréter.
///
/// La hiérarchie est `sealed` : le `switch` qui l'exploite est exhaustif, et
/// l'ajout d'un cas fait échouer la compilation de tous les endroits à
/// compléter.
///
/// Ce qui **n'est pas** ici : le produit absent. Un code-barres sans fiche est
/// une réponse valide du service, donc une valeur, pas une erreur. Le
/// repository renvoie `null`.
sealed class ApiFailure implements Exception {
  const ApiFailure();

  /// Traduit une erreur de `dio` en cas nommé.
  factory ApiFailure.from(Object error) {
    if (error is! DioException) {
      return const MalformedResponse();
    }

    // Un corps que `dio` n'a pas su décoder arrive sous cette forme. Le
    // signaler comme une panne réseau induirait en erreur : le service a
    // répondu, c'est sa réponse qui est inexploitable.
    if (error.error is FormatException) {
      return const MalformedResponse();
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const RequestTimeout();
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return const NetworkUnreachable();
      case DioExceptionType.cancel:
        // L'annulation est délibérée : elle ne remonte jamais jusqu'à l'écran,
        // et le repository la laisse passer.
        return const NetworkUnreachable();
      case DioExceptionType.badCertificate:
        return const NetworkUnreachable();
      case DioExceptionType.badResponse:
        return ApiFailure.fromStatus(
          error.response?.statusCode ?? 0,
          retryAfter: _retryAfter(error.response),
        );
    }
  }

  /// Traduit un statut HTTP en cas nommé.
  factory ApiFailure.fromStatus(int statusCode, {Duration? retryAfter}) {
    if (statusCode == 401 || statusCode == 403) {
      return const Unauthorized();
    }
    if (statusCode == 429) {
      return RateLimited(retryAfter: retryAfter);
    }
    return ServerFailure(statusCode: statusCode);
  }

  /// Durée annoncée par l'en-tête `Retry-After`, en secondes.
  ///
  /// Le service la renvoie sur tout `429` et tout `503`. En contexte
  /// navigateur, elle n'est lisible que parce que le service la déclare dans
  /// `Access-Control-Expose-Headers` : sans cela, le navigateur masque
  /// l'en-tête et le code ci-dessous ne verrait rien.
  static Duration? _retryAfter(Response<dynamic>? response) {
    final value = response?.headers.value('retry-after');
    final seconds = int.tryParse(value ?? '');
    return seconds == null ? null : Duration(seconds: seconds);
  }
}

/// Le service n'a pas été joint : pas de réseau, DNS muet, serveur arrêté,
/// ou réponse refusée par la politique CORS du navigateur, que seule la
/// console nomme.
final class NetworkUnreachable extends ApiFailure {
  const NetworkUnreachable();
}

/// Le service a été joint, mais n'a pas répondu dans le délai imparti.
final class RequestTimeout extends ApiFailure {
  const RequestTimeout();
}

/// Trop de requêtes. `retryAfter` indique au bout de combien de temps réessayer.
final class RateLimited extends ApiFailure {
  const RateLimited({this.retryAfter});

  final Duration? retryAfter;
}

/// Jeton absent, expiré ou refusé.
///
/// Modélisé dès maintenant, bien que le service du cours n'exige un jeton qu'à
/// partir de la séance 6 : un `401` traité comme une panne quelconque donne un
/// message inexploitable, là où ce cas appelle une reconnexion.
final class Unauthorized extends ApiFailure {
  const Unauthorized();
}

/// Le service a répondu par une erreur.
final class ServerFailure extends ApiFailure {
  const ServerFailure({required this.statusCode});

  final int statusCode;
}

/// La réponse est illisible : corps vide, JSON tronqué, forme inattendue.
final class MalformedResponse extends ApiFailure {
  const MalformedResponse();
}
