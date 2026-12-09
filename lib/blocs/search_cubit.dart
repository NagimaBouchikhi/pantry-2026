import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:pantry/blocs/search_state.dart';
import 'package:pantry/data/api_failure.dart';
import 'package:pantry/data/product_repository.dart';

/// La recherche dans un `Cubit` : l'étape 1 du TP, gardée pour la comparer
/// à `SearchBloc`.
///
/// L'écran appelle des méthodes au lieu d'ajouter des événements. La
/// recherche part à la validation, comme en séance 4 : un `Cubit` n'a pas de
/// transformer, rien ne filtre des appels faits à chaque frappe.
///
/// Sans `restartable`, la course se règle à la main, comme dans l'écran de la
/// séance 4 : le jeton de la requête courante est comparé après l'attente.
class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._repository) : super(const SearchEmpty());

  final ProductRepository _repository;

  /// Jeton de la requête en cours.
  CancelToken? _inFlight;

  /// Termes de la dernière recherche, repris par la pagination.
  String _terms = '';

  static final _barcodePattern = RegExp(r'^\d+$');

  /// Appelée par l'écran à la validation de la saisie.
  Future<void> search(String terms) => _search(terms.trim(), 1);

  /// Appelée par l'écran quand une autre page de résultats est demandée.
  Future<void> loadPage(int page) => _search(_terms, page);

  Future<void> _search(String terms, int page) async {
    _terms = terms;
    _inFlight?.cancel('nouvelle recherche');
    _inFlight = null;

    if (terms.isEmpty) {
      emit(const SearchEmpty());
      return;
    }

    final token = CancelToken();
    _inFlight = token;
    emit(const SearchLoading());

    try {
      final next = _barcodePattern.hasMatch(terms)
          ? await _byBarcode(terms, token)
          : await _byTerms(terms, page, token);

      // Une recherche remplacée ne doit pas écraser l'état de celle qui lui a
      // succédé. `isClosed` remplace le `mounted` de l'écran : `emit` sur un
      // cubit fermé lève une exception.
      if (isClosed || token != _inFlight) {
        return;
      }
      emit(next);
    } on ApiFailure catch (failure) {
      if (isClosed || token != _inFlight) {
        return;
      }
      emit(SearchError(failure: failure));
    } on DioException catch (error) {
      // Seule l'annulation remonte sous cette forme. Elle est délibérée : la
      // recherche qui l'a provoquée émettra son propre état.
      if (!CancelToken.isCancel(error)) {
        rethrow;
      }
    }
  }

  Future<SearchState> _byBarcode(String barcode, CancelToken token) async {
    final product = await _repository.fetchByBarcode(
      barcode,
      cancelToken: token,
    );
    if (product == null) {
      return SearchEmpty(terms: barcode);
    }
    return SearchData(
      page: ProductPage(products: [product], count: 1, page: 1, pageSize: 1),
    );
  }

  Future<SearchState> _byTerms(
    String terms,
    int page,
    CancelToken token,
  ) async {
    final results = await _repository.search(
      terms,
      page: page,
      cancelToken: token,
    );
    if (results.products.isEmpty) {
      return SearchEmpty(terms: terms);
    }
    return SearchData(page: results);
  }

  /// La requête en cours n'a plus de destinataire quand le cubit se ferme,
  /// c'est-à-dire quand l'écran qui l'a créé disparaît.
  @override
  Future<void> close() {
    _inFlight?.cancel('recherche fermée');
    return super.close();
  }
}
