import 'package:freezed_annotation/freezed_annotation.dart';

import 'package:pantry/models/product.dart';

part 'stock_state.freezed.dart';

/// Ce que l'écran de stock affiche : la liste, et le filtre de recherche.
///
/// Deux champs qui changent indépendamment. Filtrer ne touche pas à la liste,
/// ajouter un produit ne touche pas au filtre : `copyWith` produit le nouvel
/// état en ne nommant que ce qui change.
///
/// `freezed` écrit aussi l'égalité par valeur, listes comprises. Émettre un
/// état égal au précédent ne reconstruit donc rien.
@freezed
abstract class StockState with _$StockState {
  const factory StockState({
    @Default(<Product>[]) List<Product> products,
    @Default('') String query,
  }) = _StockState;

  const StockState._();

  /// Produits retenus par le filtre, sur le nom et la marque.
  ///
  /// Calculé à la demande plutôt que stocké : une valeur dérivée stockée à
  /// côté de sa source finit toujours par s'en écarter.
  List<Product> get visibleProducts {
    if (query.isEmpty) {
      return products;
    }
    return [
      for (final product in products)
        if ((product.name?.toLowerCase() ?? '').contains(query) ||
            (product.brand?.toLowerCase() ?? '').contains(query))
          product,
    ];
  }
}
