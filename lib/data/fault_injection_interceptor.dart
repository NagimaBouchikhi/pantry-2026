import 'dart:math';

import 'package:dio/dio.dart';

/// Panne demandée au lancement, transmise au service par `_fault`.
///
/// ```bash
/// flutter run -d chrome --dart-define=PANTRY_FAULT=500
/// ```
///
/// Valeurs reconnues : `500`, `503`, `429`, `401`, `empty`, `malformed`,
/// `timeout`, `offline`. Vide par défaut.
const String injectedFault = String.fromEnvironment('PANTRY_FAULT');

/// Retard demandé au lancement, transmis par `_delay_ms`.
///
/// Un nombre de millisecondes retarde toutes les requêtes d'autant :
///
/// ```bash
/// flutter run -d chrome --dart-define=PANTRY_DELAY_MS=3000
/// ```
///
/// `random` tire un retard différent pour chaque requête, entre 0 et 3 s. Deux
/// requêtes parties dans un ordre peuvent alors revenir dans l'autre, ce qu'un
/// retard fixe ne produit jamais :
///
/// ```bash
/// flutter run -d chrome --dart-define=PANTRY_DELAY_MS=random
/// ```
const String injectedDelay = String.fromEnvironment('PANTRY_DELAY_MS');

/// Pose les paramètres de panne sur **chaque** requête.
///
/// **Ce fichier n'est pas l'objet du TP.** Il sert à vérifier les états
/// d'interface : sans lui, l'état d'erreur ne s'observe qu'en coupant le
/// réseau, et l'état de chargement passe trop vite pour être vu.
///
/// Les valeurs sont fixées à la compilation. Un hot reload ne les relit pas :
/// en changer impose d'arrêter l'application et de la relancer.
///
/// L'intercepteur s'enregistre **avant** `OfflineMocksInterceptor`. Les
/// intercepteurs voient la requête dans leur ordre d'enregistrement, et celui
/// des mocks doit trouver les paramètres déjà posés.
///
/// `offline` fait exception : la requête n'est pas envoyée, l'intercepteur
/// la rejette par une erreur de connexion, comme un réseau coupé. Un service
/// qui répond ne peut pas simuler sa propre absence.
class FaultInjectionInterceptor extends Interceptor {
  static final _random = Random();

  /// Plafond du retard aléatoire, en millisecondes.
  static const _maxRandomDelay = 3000;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (injectedFault == 'offline') {
      handler.reject(
        DioException.connectionError(
          requestOptions: options,
          reason: 'simulated connection error',
        ),
      );
      return;
    }
    if (injectedFault.isNotEmpty) {
      options.queryParameters['_fault'] = injectedFault;
    }
    final delay = _delay();
    if (delay > 0) {
      options.queryParameters['_delay_ms'] = delay;
    }
    handler.next(options);
  }

  int _delay() {
    if (injectedDelay == 'random') {
      return _random.nextInt(_maxRandomDelay + 1);
    }
    return int.tryParse(injectedDelay) ?? 0;
  }
}
