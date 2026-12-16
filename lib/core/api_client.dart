import 'package:dio/dio.dart';

import 'package:pantry/data/fault_injection_interceptor.dart';
import 'package:pantry/data/offline_mocks_interceptor.dart';

/// URL de base du service interrogé par l'application : le service du cours,
/// par défaut.
///
/// La valeur est lue **à la compilation**, et n'est écrite dans aucun widget.
/// Une autre adresse se passe au lancement :
///
/// ```bash
/// flutter run -d chrome --dart-define=PANTRY_API_BASE_URL=http://localhost:8080/
/// ```
///
/// Le service du cours imite la forme d'Open Food Facts : mêmes chemins, mêmes
/// enveloppes. Changer cette URL suffit donc à passer du miroir à l'API
/// publique, sans modifier le code. La séance 10 distingue ce mécanisme,
/// `--dart-define`, des flavors (`--flavor`).
const String apiBaseUrl = String.fromEnvironment(
  'PANTRY_API_BASE_URL',
  defaultValue: 'https://pantry.systmd.tech/',
);

/// Sert les réponses depuis `assets/mocks/` au lieu du réseau.
///
/// Faux par défaut : l'application interroge le service du cours. Quand il est
/// injoignable, les mocks prennent le relais, par une option de lancement et
/// non par une modification de code :
///
/// ```bash
/// flutter run -d chrome --dart-define=PANTRY_OFFLINE=true
/// ```
const bool useOfflineMocks = bool.fromEnvironment('PANTRY_OFFLINE');

/// Construit le client HTTP de l'application.
///
/// Les deux délais sont courts et explicites. Sans eux, `dio` attend
/// indéfiniment : une requête perdue laisse l'écran en chargement pour
/// toujours, ce qui se voit en salle dès qu'une connexion est instable.
///
/// `validateStatus` accepte tous les statuts inférieurs à 500. Les `4xx` ne
/// lèvent donc pas d'exception et sont lus comme des réponses, ce qui est
/// nécessaire pour traiter le `404` d'un produit absent comme un cas nominal
/// plutôt que comme une panne.
Dio createDio({Interceptor? authInterceptor}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 5),
      validateStatus: (status) => status != null && status < 500,
    ),
  );
  if (authInterceptor != null) {
    dio.interceptors.add(authInterceptor);
  }

  // L'ordre compte : les intercepteurs voient la requête dans leur ordre
  // d'enregistrement, et les mocks doivent trouver les paramètres de panne
  // déjà posés.
  dio.interceptors.add(FaultInjectionInterceptor());
  if (useOfflineMocks) {
    dio.interceptors.add(OfflineMocksInterceptor());
  }

  return dio;
}
