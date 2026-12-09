import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:pantry/blocs/search_event.dart';
import 'package:pantry/blocs/search_state.dart';
import 'package:pantry/core/debounce.dart';
import 'package:pantry/data/api_failure.dart';
import 'package:pantry/data/product_repository.dart';

EventTransformer<E> debounceRestartable<E>(Duration duration) {
  return (events, mapper) =>
      restartable<E>()(debounced(events, duration), mapper);
}

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc(this._repository) : super(const SearchEmpty()) {
    on<SearchTermsChanged>(
      _onTermsChanged,
      transformer: debounceRestartable(const Duration(milliseconds: 300)),
    );

    on<SearchPageRequested>(_onPageRequested, transformer: restartable());
  }

  final ProductRepository _repository;

  String _terms = '';

  CancelToken? _inFlight;

  static final _barcodePattern = RegExp(r'^\d+$');

  Future<void> _onTermsChanged(
    SearchTermsChanged event,
    Emitter<SearchState> emit,
  ) async {
    _terms = event.terms.trim();
    final terms = _terms;

    if (terms.isEmpty) {
      _cancelInFlight();
      emit(const SearchEmpty());
      return;
    }

    await _load(
      emit,
      (token) => _barcodePattern.hasMatch(terms)
          ? _byBarcode(terms, token)
          : _byTerms(terms, 1, token),
    );
  }

  Future<void> _onPageRequested(
    SearchPageRequested event,
    Emitter<SearchState> emit,
  ) async {
    if (_terms.isEmpty || _barcodePattern.hasMatch(_terms)) return;
    final terms = _terms;
    await _load(emit, (token) => _byTerms(terms, event.page, token));
  }

  Future<void> _load(
    Emitter<SearchState> emit,
    Future<SearchState> Function(CancelToken token) request,
  ) async {
    _cancelInFlight();
    final token = CancelToken();
    _inFlight = token;

    emit(const SearchLoading());
    try {
      emit(await request(token));
    } on ApiFailure catch (failure) {
      emit(SearchError(failure: failure));
    } on DioException catch (error) {
      if (!CancelToken.isCancel(error)) rethrow;
    }
  }

  void _cancelInFlight() {
    _inFlight?.cancel('recherche remplacée');
    _inFlight = null;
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
    _cancelInFlight();
    return super.close();
  }
}
