import 'dart:async';

/// Flux qui ne laisse passer un élément qu'après [duration] sans nouvel
/// élément.
///
/// **Ce fichier n'est pas l'objet du TP.** Le paquet `stream_transform` fournit
/// ce comportement sous le nom `debounce`, mais il n'est qu'une dépendance
/// transitive du projet : l'importer directement serait signalé par
/// `flutter analyze`.
///
/// Une saisie de sept caractères tapés à la suite produit sept éléments en
/// entrée, et un seul en sortie : le dernier, une fois la frappe arrêtée.
///
/// Le flux renvoyé se compose avec un transformer de `bloc_concurrency`.
/// Cette composition est l'objet du TP.
///
/// À la fermeture du flux source, un élément encore en attente est abandonné :
/// le bloc qui le consommait est en train de se fermer.
Stream<T> debounced<T>(Stream<T> source, Duration duration) {
  StreamSubscription<T>? subscription;
  Timer? timer;
  late final StreamController<T> controller;

  controller = StreamController<T>(
    onListen: () {
      subscription = source.listen(
        (event) {
          timer?.cancel();
          timer = Timer(duration, () => controller.add(event));
        },
        onError: controller.addError,
        onDone: () {
          timer?.cancel();
          unawaited(controller.close());
        },
      );
    },
    onPause: () => subscription?.pause(),
    onResume: () => subscription?.resume(),
    onCancel: () {
      timer?.cancel();
      return subscription?.cancel();
    },
  );

  return controller.stream;
}
