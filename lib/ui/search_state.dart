import 'package:pantry/data/api_failure.dart';
import 'package:pantry/data/product_repository.dart';

/// Les quatre états d'un écran qui dépend du réseau.
///
/// Un booléen `isLoading` et une liste nullable laissent exister des
/// combinaisons qui n'ont pas de sens : chargement avec des résultats, erreur
/// et données en même temps. Une hiérarchie `sealed` rend ces combinaisons
/// impossibles à écrire.
///
/// Le `switch` qui l'exploite est exhaustif. Ajouter un cinquième état fait
/// échouer la compilation partout où il faudra le traiter, ce qu'aucune chaîne
/// de `if` ne garantit.
sealed class SearchState {
  const SearchState();
}

/// Aucun résultat à afficher.
///
/// Couvre deux situations qui appellent le même écran et deux textes
/// différents : la recherche n'a pas encore été lancée, ou elle n'a rien
/// trouvé. [terms] permet de les distinguer.
final class SearchEmpty extends SearchState {
  const SearchEmpty({this.terms = ''});

  final String terms;

  bool get isInitial => terms.isEmpty;
}

/// Une requête est en cours.
final class SearchLoading extends SearchState {
  const SearchLoading();
}

/// Des résultats sont disponibles.
final class SearchData extends SearchState {
  const SearchData({required this.page});

  final ProductPage page;
}

/// La requête n'a pas abouti.
final class SearchError extends SearchState {
  const SearchError({required this.failure});

  final ApiFailure failure;
}
