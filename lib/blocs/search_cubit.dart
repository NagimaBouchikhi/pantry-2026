import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:pantry/blocs/search_state.dart';
import 'package:pantry/data/api_failure.dart';
import 'package:pantry/data/product_repository.dart';

class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._repository) : super(const SearchEmpty());

  final ProductRepository _repository;

  CancelToken? _inFlight;

  static final _barcodePattern = RegExp(r'^\d+$');

  Future<void> search(String rawTerms, {int page = 1}) async {
    final terms = rawTerms.trim();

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

      if (isClosed || token != _inFlight) return;
      emit(next);
    } on ApiFailure catch (failure) {
      if (isClosed || token != _inFlight) return;
      emit(SearchError(failure: failure));
    } on DioException catch (error) {
      if (!CancelToken.isCancel(error)) rethrow;
    }
  }

  Future<SearchState> _byBarcode(String barcode, CancelToken token) async {
    final product = await _repository.fetchByBarcode(
      barcode,
      cancelToken: token,
    );
    if (product == null) return SearchEmpty(terms: barcode);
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
    if (results.products.isEmpty) return SearchEmpty(terms: terms);
    return SearchData(page: results);
  }

  @override
  Future<void> close() {
    _inFlight?.cancel('écran quitté');
    return super.close();
  }
}
